package app

import (
 "database/sql"
 "errors"
 "net/http"
 "strings"
)
func (a *App) catalog(w http.ResponseWriter,r *http.Request){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT p.id,p.sku,p.item_name,p.category,p.brand,p.kind,p.unit,p.price_customer,p.price_wholesale,p.location,p.is_oil_service,
 COALESCE(SUM(s.qty),0) AS qty_total,
 COALESCE(SUM(s.qty) FILTER(WHERE s.branch_code='BM1'),0) AS bm1,
 COALESCE(SUM(s.qty) FILTER(WHERE s.branch_code='BM2'),0) AS bm2,
 COALESCE(SUM(s.qty) FILTER(WHERE s.branch_code='BM3'),0) AS bm3
 FROM products p LEFT JOIN stocks s ON s.product_id=p.id WHERE p.active GROUP BY p.id ORDER BY p.item_name LIMIT 3000) x`)
}
func (a *App) po(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT po.po_no,po.branch_code,s.name AS supplier,p.id AS product_id,p.item_name,l.ordered_qty,l.received_qty,
 l.ordered_qty-l.received_qty AS balance,l.unit_cost
 FROM purchase_orders po JOIN suppliers s ON s.id=po.supplier_id JOIN po_lines l ON l.po_no=po.po_no JOIN products p ON p.id=l.product_id
 WHERE ($1='' OR po.branch_code=$1) AND l.received_qty<l.ordered_qty ORDER BY po.po_no,p.item_name LIMIT 1000) x`,b)
}
func (a *App) suppliers(w http.ResponseWriter,r *http.Request){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (SELECT id,name FROM suppliers ORDER BY name) x`)
}
func (a *App) receipts(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT r.id,r.branch_code,r.po_no,r.delivery_no,r.qty,r.created_at,p.item_name,s.name AS supplier,l.unit_cost
 FROM stock_receipts r JOIN products p ON p.id=r.product_id JOIN purchase_orders po ON po.po_no=r.po_no JOIN suppliers s ON s.id=po.supplier_id JOIN po_lines l ON l.po_no=r.po_no AND l.product_id=r.product_id
 WHERE ($1='' OR r.branch_code=$1) ORDER BY r.created_at DESC LIMIT 250) x`,b)
}
func (a *App) returns(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT r.id,r.branch_code,r.ref_no,r.qty,r.reason,r.created_at,p.item_name,s.name AS supplier
 FROM stock_returns r JOIN products p ON p.id=r.product_id JOIN suppliers s ON s.id=r.supplier_id
 WHERE ($1='' OR r.branch_code=$1) ORDER BY r.created_at DESC LIMIT 250) x`,b)
}
type receiptInput struct{ PONo string `json:"po_no"`; ProductID int64 `json:"product_id"`; Qty int `json:"qty"`; DeliveryNo string `json:"delivery_no"` }
func (a *App) createReceipt(w http.ResponseWriter,r *http.Request,p Principal){
 var q receiptInput;if !readJSON(w,r,&q){return}
 q.PONo=clean(q.PONo,100);q.DeliveryNo=clean(q.DeliveryNo,100)
 if q.PONo==""||q.DeliveryNo==""||q.ProductID<=0||q.Qty<=0||q.Qty>100000{fail(w,400,"PO, barang, qty, dan nomor surat jalan wajib");return}
 ctx:=r.Context();tx,e:=a.db.BeginTx(ctx,nil);if e!=nil{serverError(w,e);return};defer tx.Rollback()
 var id int64
 // PO must exist for the logged-in branch and product must be physical.
 e=tx.QueryRowContext(ctx,`INSERT INTO stock_receipts(branch_code,po_no,product_id,qty,delivery_no,received_by)
 SELECT $1,po.po_no,pl.product_id,$4,$5,$6 FROM purchase_orders po JOIN po_lines pl ON pl.po_no=po.po_no JOIN products p ON p.id=pl.product_id
 WHERE po.branch_code=$1 AND po.po_no=$2 AND pl.product_id=$3 AND p.kind='part' AND p.active
 ON CONFLICT(branch_code,po_no,product_id,delivery_no) DO NOTHING RETURNING id`,p.Branch,q.PONo,q.ProductID,q.Qty,q.DeliveryNo,p.ID).Scan(&id)
 if errors.Is(e,sql.ErrNoRows){fail(w,409,"PO tidak valid untuk cabang ini atau surat jalan sudah tercatat");return}else if e!=nil{serverError(w,e);return}
 res,e:=tx.ExecContext(ctx,`UPDATE po_lines SET received_qty=received_qty+$3 WHERE po_no=$1 AND product_id=$2 AND received_qty+$3<=ordered_qty`,q.PONo,q.ProductID,q.Qty)
 if e!=nil{serverError(w,e);return};n,e:=res.RowsAffected();if e!=nil{serverError(w,e);return};if n!=1{fail(w,409,"Jumlah melebihi saldo PO");return}
 if _,e=tx.ExecContext(ctx,`INSERT INTO stocks(product_id,branch_code,qty) VALUES($1,$2,$3) ON CONFLICT(product_id,branch_code) DO UPDATE SET qty=stocks.qty+EXCLUDED.qty`,q.ProductID,p.Branch,q.Qty);e!=nil{serverError(w,e);return}
 if e=tx.Commit();e!=nil{serverError(w,e);return};jsonResponse(w,201,map[string]any{"id":id})
}
type returnInput struct{ SupplierID int64 `json:"supplier_id"`; ProductID int64 `json:"product_id"`; Qty int `json:"qty"`; Reason string `json:"reason"`; RefNo string `json:"ref_no"` }
func (a *App) createReturn(w http.ResponseWriter,r *http.Request,p Principal){
 var q returnInput;if !readJSON(w,r,&q){return}
 q.Reason=clean(q.Reason,500);q.RefNo=clean(q.RefNo,100)
 if q.SupplierID<=0||q.ProductID<=0||q.Qty<1||q.Qty>100000||strings.TrimSpace(q.Reason)==""||q.RefNo==""{fail(w,400,"Supplier, barang, qty, referensi, dan alasan wajib");return}
 ctx:=r.Context();tx,e:=a.db.BeginTx(ctx,nil);if e!=nil{serverError(w,e);return};defer tx.Rollback()
 var id int64
 e=tx.QueryRowContext(ctx,`INSERT INTO stock_returns(branch_code,product_id,supplier_id,qty,reason,ref_no,created_by)
 SELECT $1,p.id,s.id,$4,$5,$6,$7 FROM products p CROSS JOIN suppliers s WHERE p.id=$2 AND p.kind='part' AND p.active AND s.id=$3
 ON CONFLICT(branch_code,ref_no,product_id) DO NOTHING RETURNING id`,p.Branch,q.ProductID,q.SupplierID,q.Qty,q.Reason,q.RefNo,p.ID).Scan(&id)
 if errors.Is(e,sql.ErrNoRows){fail(w,409,"Barang/supplier tidak valid atau referensi retur sudah ada");return}else if e!=nil{serverError(w,e);return}
 res,e:=tx.ExecContext(ctx,`UPDATE stocks SET qty=qty-$3 WHERE product_id=$1 AND branch_code=$2 AND qty>=$3`,q.ProductID,p.Branch,q.Qty)
 if e!=nil{serverError(w,e);return};n,e:=res.RowsAffected();if e!=nil{serverError(w,e);return};if n!=1{fail(w,409,"Stok tidak cukup untuk retur");return}
 if e=tx.Commit();e!=nil{serverError(w,e);return};jsonResponse(w,201,map[string]any{"id":id})
}
