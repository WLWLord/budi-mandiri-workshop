package app

import (
 "bytes"
 "database/sql"
 "errors"
 "fmt"
 "net/http"
 "strconv"
 "strings"
)

// Minimal printable PDFs using the standard Helvetica font. Long reports paginate.
func escapePDF(s string) string {
 var b strings.Builder
 for _,r:=range s {
  switch r {case '\\','(',')':b.WriteByte('\\');b.WriteRune(r)
  default:if r>=32&&r<=126{b.WriteRune(r)}else{b.WriteByte('?')}}
 }
 return b.String()
}
func wrapLine(s string,n int) []string {
 var out []string
 for len([]rune(s))>n {r:=[]rune(s);out=append(out,string(r[:n]));s=string(r[n:])}
 return append(out,s)
}
func makePDF(title string, lines []string) []byte {
 var wrapped []string
 for _,l:=range lines{wrapped=append(wrapped,wrapLine(l,86)...)}
 var pages [][]string
 for len(wrapped)>0{n:=len(wrapped);if n>43{n=43};pages=append(pages,wrapped[:n]);wrapped=wrapped[n:]}
 if len(pages)==0{pages=append(pages,[]string{""})}
 var objects []string
 objects=append(objects,"<< /Type /Catalog /Pages 2 0 R >>")
 var kids strings.Builder
 for i:=range pages{fmt.Fprintf(&kids,"%d 0 R ",4+i*2)}
 objects=append(objects,fmt.Sprintf("<< /Type /Pages /Kids [%s] /Count %d >>",kids.String(),len(pages)))
 objects=append(objects,"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
 for i,page:=range pages {
  pageNo:=4+i*2
  objects=append(objects,fmt.Sprintf("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents %d 0 R >>",pageNo+1))
  var text strings.Builder
  fmt.Fprintf(&text,"BT /F1 16 Tf 44 795 Td (%s) Tj /F1 11 Tf 0 -24 Td (%s) Tj 0 -24 Td ",escapePDF(title),escapePDF("Budi Mandiri Workshop  |  Halaman "+strconv.Itoa(i+1)))
  for _,line:=range page{fmt.Fprintf(&text,"(%s) Tj 0 -16 Td ",escapePDF(line))}
  text.WriteString("ET\n")
  stream:=text.String();objects=append(objects,fmt.Sprintf("<< /Length %d >>\nstream\n%sendstream",len(stream),stream))
 }
 var b bytes.Buffer;b.WriteString("%PDF-1.4\n")
 offsets:=[]int{0}
 for i,obj:=range objects{offsets=append(offsets,b.Len());fmt.Fprintf(&b,"%d 0 obj\n%s\nendobj\n",i+1,obj)}
 xref:=b.Len();fmt.Fprintf(&b,"xref\n0 %d\n0000000000 65535 f \n",len(offsets))
 for _,off:=range offsets[1:]{fmt.Fprintf(&b,"%010d 00000 n \n",off)}
 fmt.Fprintf(&b,"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n",len(offsets),xref)
 return b.Bytes()
}
func pdfResponse(w http.ResponseWriter,name,title string,lines []string){
 b:=makePDF(title,lines);w.Header().Set("Content-Type","application/pdf");w.Header().Set("Content-Disposition",`inline; filename="`+name+`"`);w.Header().Set("Content-Length",strconv.Itoa(len(b)));w.WriteHeader(200);_,_=w.Write(b)
}
func (a *App) printSPK(w http.ResponseWriter,r *http.Request,b string){
 id,e:=strconv.ParseInt(r.URL.Query().Get("id"),10,64);if e!=nil||id<=0{fail(w,400,"ID SPK tidak valid");return}
 var branch,name,plate,model,notes,date,cashier string
 var total,paid int64
 e=a.db.QueryRowContext(r.Context(),`SELECT s.branch_code,s.customer_name,s.vehicle_plate,s.vehicle_model,s.notes,to_char(s.sold_at AT TIME ZONE 'Asia/Jakarta','DD/MM/YYYY HH24:MI'),COALESCE(u.name,'Demo'),s.total,s.paid FROM sales s LEFT JOIN users u ON u.id=s.created_by WHERE s.id=$1 AND ($2='' OR s.branch_code=$2)`,id,b).Scan(&branch,&name,&plate,&model,&notes,&date,&cashier,&total,&paid)
 if errors.Is(e,sql.ErrNoRows){fail(w,404,"SPK tidak ditemukan");return}else if e!=nil{serverError(w,e);return}
 lines:=[]string{fmt.Sprintf("Nomor SPK: SPK-%s-%d",branch,id),"Tanggal: "+date,"Cabang: "+branch,"Kasir: "+cashier,"Customer: "+name,"Plat: "+plate,"Kendaraan: "+model,"","Rincian barang / jasa | Qty x Harga","------------------------------------------------------------"}
 rows,e:=a.db.QueryContext(r.Context(),`SELECT i.item_name,i.qty,i.unit_price,COALESCE(t.name,'-') FROM sale_items i LEFT JOIN technicians t ON t.id=i.technician_id WHERE i.sale_id=$1 ORDER BY i.id`,id)
 if e!=nil{serverError(w,e);return};defer rows.Close()
 for rows.Next(){var n,t string;var q int;var p int64;if e=rows.Scan(&n,&q,&p,&t);e!=nil{serverError(w,e);return};lines=append(lines,fmt.Sprintf("%s | %d x Rp %d",n,q,p),"Teknisi: "+t)}
 if e=rows.Err();e!=nil{serverError(w,e);return}
 lines=append(lines,"------------------------------------------------------------",fmt.Sprintf("Total: Rp %d   Terbayar: Rp %d   Sisa: Rp %d",total,paid,total-paid),"Catatan: "+notes,"","Tanda tangan petugas: __________________")
 pdfResponse(w,fmt.Sprintf("SPK-%s-%d.pdf",branch,id),"SURAT PERINTAH KERJA (SPK)",lines)
}
func (a *App) printReport(w http.ResponseWriter,r *http.Request,b string){
 d,ok:=dateParam(r);if !ok{fail(w,400,"Tanggal tidak valid");return}
 var date string;var total,paid,count int64
 e:=a.db.QueryRowContext(r.Context(),`SELECT to_char(COALESCE(NULLIF($2,'')::date,(now() AT TIME ZONE 'Asia/Jakarta')::date),'DD/MM/YYYY'),COALESCE(sum(s.total),0),COALESCE(sum(s.paid),0),count(*) FROM sales s WHERE `+reportWhere,b,d).Scan(&date,&total,&paid,&count)
 if e!=nil{serverError(w,e);return}
 scope:=b;if scope==""{scope="Semua cabang"}
 lines:=[]string{"Tanggal: "+date,"Cabang: "+scope,fmt.Sprintf("Jumlah transaksi: %d | Total omzet: Rp %d",count,total),fmt.Sprintf("Dibayar: Rp %d | Piutang: Rp %d",paid,total-paid),"","Daftar transaksi","------------------------------------------------------------"}
 rows,e:=a.db.QueryContext(r.Context(),`SELECT s.id,s.branch_code,s.customer_name,s.total,s.paid FROM sales s WHERE `+reportWhere+` ORDER BY s.sold_at DESC`,b,d)
 if e!=nil{serverError(w,e);return};defer rows.Close()
 for rows.Next(){var id,t,p int64;var branch,name string;if e=rows.Scan(&id,&branch,&name,&t,&p);e!=nil{serverError(w,e);return};lines=append(lines,fmt.Sprintf("#%d  %s  %s | Rp %d | Terbayar Rp %d",id,branch,name,t,p))}
 if e=rows.Err();e!=nil{serverError(w,e);return}
 pdfResponse(w,"Laporan-Harian.pdf","LAPORAN PENJUALAN HARIAN",lines)
}
