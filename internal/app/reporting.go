package app

import (
 "net/http"
 "time"
)

const latestOil = `WITH latest AS (
 SELECT DISTINCT ON(s.plate_normalized) s.id,s.plate_normalized,s.vehicle_plate,s.vehicle_model,s.branch_code,s.customer_id,s.customer_name,s.sold_at
 FROM sales s WHERE s.plate_normalized IS NOT NULL AND EXISTS(SELECT 1 FROM sale_items i WHERE i.sale_id=s.id AND i.is_oil_service)
 ORDER BY s.plate_normalized,s.sold_at DESC,s.id DESC
 ), due AS (
 SELECT l.*, ((l.sold_at AT TIME ZONE 'Asia/Jakarta')::date + interval '6 months')::date AS due_on,
 COALESCE(c.phone,'') AS phone,c.whatsapp_opt_in
 FROM latest l JOIN customers c ON c.id=l.customer_id
 )`
func (a *App) reminders(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,latestOil+` SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT id,vehicle_plate,vehicle_model,branch_code,customer_name,sold_at,due_on,phone,whatsapp_opt_in,
 EXISTS(SELECT 1 FROM reminder_log g WHERE g.sale_id=due.id AND g.due_on=due.due_on AND status='dry_run') AS dry_run
 FROM due WHERE due_on <= (now() AT TIME ZONE 'Asia/Jakarta')::date AND ($1='' OR branch_code=$1) ORDER BY due_on LIMIT 500) x`,b)
}
func (a *App) dryRun(w http.ResponseWriter,r *http.Request,b string){
 if r.Method=="POST" {
  var body struct{};if !readJSON(w,r,&body){return}
 }
 // No WhatsApp network calls. Record only eligible, consented mock reminder jobs.
 // The global latest-oil CTE runs before branch filtering.
 var count int64
 e:=a.db.QueryRowContext(r.Context(),latestOil+`, inserted AS (
 INSERT INTO reminder_log(sale_id,plate_normalized,due_on,status)
 SELECT id,plate_normalized,due_on,'dry_run' FROM due
 WHERE due_on <= (now() AT TIME ZONE 'Asia/Jakarta')::date AND ($1='' OR branch_code=$1)
 AND whatsapp_opt_in AND phone<>'' ON CONFLICT(sale_id,due_on,status) DO NOTHING RETURNING id)
 SELECT count(*) FROM inserted`,b).Scan(&count)
 if e!=nil{serverError(w,e);return}
 jsonResponse(w,200,map[string]any{"new_jobs":count,"mode":"dry_run","message":"Simulasi saja; tidak ada pesan dikirim."})
}
func dateParam(r *http.Request)(string,bool){
 d:=r.URL.Query().Get("date");if d==""{return "",true}
 _,err:=time.Parse("2006-01-02",d);return d,err==nil
}
const reportWhere = `($1='' OR s.branch_code=$1) AND (s.sold_at AT TIME ZONE 'Asia/Jakarta')::date=COALESCE(NULLIF($2,'')::date,(now() AT TIME ZONE 'Asia/Jakarta')::date)`
const reportSummary = `SELECT jsonb_build_object(
 'date',COALESCE(NULLIF($2,'')::date,(now() AT TIME ZONE 'Asia/Jakarta')::date),
 'total',COALESCE(sum(s.total),0),'cash',COALESCE(sum(s.paid) FILTER(WHERE s.payment_method='cash'),0),
 'cashless',COALESCE(sum(s.paid) FILTER(WHERE s.payment_method IN ('cashless','transfer')),0),
 'paid',COALESCE(sum(s.paid),0),'balance',COALESCE(sum(s.total-s.paid),0),
 'transactions',count(*),'customers',count(DISTINCT s.customer_id),
 'spooring',COALESCE(sum((SELECT COALESCE(sum(i.qty),0) FROM sale_items i WHERE i.sale_id=s.id AND i.item_name ILIKE '%SPOORING%')),0),
 'service',count(*) FILTER(WHERE EXISTS(SELECT 1 FROM sale_items i JOIN products p ON p.id=i.product_id WHERE i.sale_id=s.id AND p.kind='service')),
 'mixed',count(*) FILTER(WHERE EXISTS(SELECT 1 FROM sale_items i JOIN products p ON p.id=i.product_id WHERE i.sale_id=s.id AND p.kind='service') AND EXISTS(SELECT 1 FROM sale_items i JOIN products p ON p.id=i.product_id WHERE i.sale_id=s.id AND p.kind='part')),
 'qty',COALESCE(sum((SELECT COALESCE(sum(i.qty),0) FROM sale_items i WHERE i.sale_id=s.id)),0)
 ) FROM sales s WHERE `+reportWhere
func (a *App) dashboard(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,reportSummary,b,"")
}
func (a *App) reports(w http.ResponseWriter,r *http.Request,b string){
 d,ok:=dateParam(r);if !ok{fail(w,400,"Tanggal tidak valid");return}
 queryJSON(r.Context(),a.db,w,`SELECT jsonb_build_object('summary',(`+reportSummary+`),
 'sales',(SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (`+salesSelect+` WHERE `+reportWhere+` ORDER BY s.sold_at DESC) x))`,b,d)
}
func (a *App) payables(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (`+salesSelect+`
 WHERE ($1='' OR s.branch_code=$1) AND s.paid<s.total ORDER BY due_on ASC LIMIT 500) x`,b)
}
func (a *App) performance(w http.ResponseWriter,r *http.Request,b string){
 queryJSON(r.Context(),a.db,w,`SELECT COALESCE(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (
 SELECT t.id,t.name,t.branch_code,count(i.id) AS item_count,COALESCE(sum(i.qty),0) AS total_qty,COALESCE(sum(i.qty*i.unit_price),0) AS total_value
 FROM technicians t LEFT JOIN sale_items i ON i.technician_id=t.id WHERE ($1='' OR t.branch_code=$1) GROUP BY t.id ORDER BY total_value DESC) x`,b)
}
