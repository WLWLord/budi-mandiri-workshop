package app

import (
 "database/sql"
 "errors"
 "net/http"
 "sort"
 "strings"
 "time"
)

const salesSelect = `SELECT s.id,s.branch_code,s.customer_name,s.vehicle_plate,s.vehicle_model,s.sold_at,
 s.payment_method,s.gross,s.discount,s.total,s.paid,s.total-s.paid AS balance,s.due_on,
 s.notes,COALESCE(u.name,'Demo') AS cashier,COALESCE(c.phone,'') AS phone,
 CASE WHEN s.paid=s.total THEN 'LUNAS' ELSE 'BELUM LUNAS' END AS status,
 COALESCE((SELECT string_agg(i.item_name,', ' ORDER BY i.id) FROM sale_items i WHERE i.sale_id=s.id),'') AS items
 FROM sales s LEFT JOIN users u ON u.id=s.created_by JOIN customers c ON c.id=s.customer_id`

func (a *App) salesList(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)), '[]'::jsonb) FROM (
 `+salesSelect+` WHERE ($1='' OR s.branch_code=$1)
 ORDER BY s.sold_at DESC,s.id DESC LIMIT 250) x`,b)
}
func (a *App) customers(w http.ResponseWriter,r *http.Request){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT c.id,c.name,COALESCE(c.phone,'') AS phone,c.whatsapp_opt_in,
 COALESCE((SELECT jsonb_agg(jsonb_build_object('plate',v.plate_display,'model',v.model)) FROM vehicles v WHERE v.customer_id=c.id),'[]'::jsonb) AS vehicles
 FROM customers c ORDER BY name LIMIT 500) x`)
}
func (a *App) technicians(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT id,name,branch_code FROM technicians WHERE active AND ($1='' OR branch_code=$1) ORDER BY name) x`,b)
}

type lineInput struct {
 ProductID int64 `json:"product_id"`
 Qty int `json:"qty"`
 TechnicianID int64 `json:"technician_id"`
}
type saleInput struct {
 RequestKey string `json:"request_key"`
 CustomerName string `json:"customer_name"`
 Phone string `json:"phone"`
 WhatsAppOptIn bool `json:"whatsapp_opt_in"`
 VehiclePlate string `json:"vehicle_plate"`
 VehicleModel string `json:"vehicle_model"`
 PaymentMethod string `json:"payment_method"`
 Discount int64 `json:"discount"`
 Paid int64 `json:"paid"`
 DueOn string `json:"due_on"`
 Notes string `json:"notes"`
 Items []lineInput `json:"items"`
}
func validSaleInput(q saleInput)bool {
 if strings.TrimSpace(q.CustomerName)==""||len(q.RequestKey)<8||len(q.RequestKey)>100||len(q.Items)<1||len(q.Items)>100||q.Discount<0||q.Paid<0{return false}
 if q.PaymentMethod!="cash"&&q.PaymentMethod!="cashless"&&q.PaymentMethod!="transfer"&&q.PaymentMethod!="tempo"{return false}
 for _,i:=range q.Items{if i.ProductID<=0||i.Qty<=0||i.Qty>1000||i.TechnicianID<0{return false}}
 return true
}
func (a *App) createSale(w http.ResponseWriter,r *http.Request,p Principal){
 var q saleInput;if !readJSON(w,r,&q){return}
 if !validSaleInput(q){fail(w,400,"Lengkapi data customer, item, pembayaran, dan jumlah");return}
 q.CustomerName=clean(q.CustomerName,150);q.Phone=clean(q.Phone,32);q.VehiclePlate=clean(q.VehiclePlate,32);q.VehicleModel=clean(q.VehicleModel,120);q.Notes=clean(q.Notes,1000)
 if q.DueOn!="" {if _,e:=time.Parse("2006-01-02",q.DueOn);e!=nil{fail(w,400,"Tanggal jatuh tempo tidak valid");return}}
 if q.Phone=="" {q.WhatsAppOptIn=false} else if len(strings.TrimPrefix(q.Phone,"+"))<8 || len(strings.TrimPrefix(q.Phone,"+"))>15 {fail(w,400,"Panjang no HP tidak valid");return}
 for i,c:=range q.Phone{if (c<'0'||c>'9')&&!(i==0&&c=='+'){fail(w,400,"No HP hanya angka, atau awalan +");return}}
 ctx:=r.Context()
 var existing int64
 e:=a.db.QueryRowContext(ctx,"SELECT id FROM sales WHERE branch_code=$1 AND request_key=$2",p.Branch,q.RequestKey).Scan(&existing)
 if e==nil {jsonResponse(w,200,map[string]any{"id":existing,"existing":true});return} else if !errors.Is(e,sql.ErrNoRows){serverError(w,e);return}
 tx,e:=a.db.BeginTx(ctx,nil);if e!=nil{serverError(w,e);return};defer tx.Rollback()
 // Acquire product stock in stable order, preventing inconsistent concurrent sales.
 sort.SliceStable(q.Items,func(i,j int)bool{return q.Items[i].ProductID<q.Items[j].ProductID})
 type resolved struct{lineInput;Name,Kind string;Price,Cost int64;Oil bool}
 var items []resolved;var gross int64
 for _,i:=range q.Items {
  d:=resolved{lineInput:i}
  e=tx.QueryRowContext(ctx,`SELECT item_name,kind,price_customer,cost,is_oil_service FROM products WHERE id=$1 AND active`,i.ProductID).Scan(&d.Name,&d.Kind,&d.Price,&d.Cost,&d.Oil)
  if errors.Is(e,sql.ErrNoRows){fail(w,400,"Item tidak tersedia");return}else if e!=nil{serverError(w,e);return}
  if d.Oil && plate(q.VehiclePlate)==""{fail(w,400,"Plat kendaraan wajib untuk jasa ganti oli");return}
  if d.Price>1_000_000_000_000 {fail(w,400,"Harga di luar batas");return}
  if i.TechnicianID>0 {
   var ok bool
   if e=tx.QueryRowContext(ctx,`SELECT EXISTS(SELECT 1 FROM technicians WHERE id=$1 AND branch_code=$2 AND active)`,i.TechnicianID,p.Branch).Scan(&ok);e!=nil{serverError(w,e);return};if !ok{fail(w,400,"Teknisi tidak sesuai cabang");return}
  }
  if d.Kind=="part"{
   res,err:=tx.ExecContext(ctx,`UPDATE stocks SET qty=qty-$3 WHERE product_id=$1 AND branch_code=$2 AND qty >= $3`,i.ProductID,p.Branch,i.Qty)
   if err!=nil{serverError(w,err);return};n,err:=res.RowsAffected();if err!=nil{serverError(w,err);return};if n!=1{fail(w,409,"Stok cabang tidak cukup: "+d.Name);return}
  }
  gross+=d.Price*int64(i.Qty);items=append(items,d)
 }
 if gross<q.Discount||q.Paid>gross-q.Discount{fail(w,400,"Diskon atau pembayaran tidak sesuai total");return}
 if q.Paid<gross-q.Discount && q.DueOn==""{fail(w,400,"Tanggal jatuh tempo wajib untuk piutang");return}
 var customerID int64
 e=tx.QueryRowContext(ctx,`INSERT INTO customers(name,phone,whatsapp_opt_in) VALUES($1,NULLIF($2,''),$3)
 ON CONFLICT(phone) DO UPDATE SET name=EXCLUDED.name,whatsapp_opt_in=EXCLUDED.whatsapp_opt_in RETURNING id`,q.CustomerName,q.Phone,q.WhatsAppOptIn).Scan(&customerID)
 if e!=nil{serverError(w,e);return}
 norm:=plate(q.VehiclePlate)
 if norm!=""{
  if _,e=tx.ExecContext(ctx,`INSERT INTO vehicles(plate_normalized,plate_display,model,customer_id) VALUES($1,$2,$3,$4) ON CONFLICT(plate_normalized) DO UPDATE SET plate_display=EXCLUDED.plate_display, model=EXCLUDED.model, customer_id=EXCLUDED.customer_id`,norm,q.VehiclePlate,q.VehicleModel,customerID);e!=nil{serverError(w,e);return}
 }
 var id int64
 e=tx.QueryRowContext(ctx,`INSERT INTO sales(branch_code,created_by,customer_id,customer_name,vehicle_plate,plate_normalized,vehicle_model,payment_method,gross,discount,paid,due_on,notes,request_key) VALUES($1,$2,$3,$4,$5,NULLIF($6,''),$7,$8,$9,$10,$11,NULLIF($12,'')::date,$13,$14) ON CONFLICT(branch_code,request_key) DO NOTHING RETURNING id`,p.Branch,p.ID,customerID,q.CustomerName,q.VehiclePlate,norm,q.VehicleModel,q.PaymentMethod,gross,q.Discount,q.Paid,q.DueOn,q.Notes,q.RequestKey).Scan(&id)
 if errors.Is(e,sql.ErrNoRows){fail(w,409,"Transaksi telah diproses. Muat ulang daftar Sales.");return}else if e!=nil{serverError(w,e);return}
 for _,i:=range items{
  _,e=tx.ExecContext(ctx,`INSERT INTO sale_items(sale_id,product_id,item_name,qty,unit_price,unit_cost,technician_id,is_oil_service) VALUES($1,$2,$3,$4,$5,$6,NULLIF($7,0),$8)`,id,i.ProductID,i.Name,i.Qty,i.Price,i.Cost,i.TechnicianID,i.Oil)
  if e!=nil{serverError(w,e);return}
 }
 if e=tx.Commit();e!=nil{serverError(w,e);return}
 jsonResponse(w,201,map[string]any{"id":id,"total":gross-q.Discount,"paid":q.Paid})
}
