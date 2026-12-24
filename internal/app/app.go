package app

import (
 "context"
 "crypto/rand"
 "crypto/sha256"
 "crypto/subtle"
 "database/sql"
 "encoding/hex"
 "encoding/json"
 "errors"
 "fmt"
 "io"
 "log"
 "net/http"
 "os"
 "strings"
 "sync"
 "time"

 _ "github.com/jackc/pgx/v5/stdlib"
 "golang.org/x/crypto/bcrypt"
)

type App struct { db *sql.DB; secure bool }
type Principal struct {
 ID int64 `json:"id"`
 Username string `json:"username"`
 Name string `json:"name"`
 Role string `json:"role"`
 Branch string `json:"branch"`
}

var dbOnce sync.Once
var singleton *App
var initErr error

func Default() (*App,error) {
 dbOnce.Do(func(){
  url:=os.Getenv("DATABASE_URL")
  if url=="" { initErr=errors.New("DATABASE_URL missing");return }
  db,err:=sql.Open("pgx",url)
  if err!=nil {initErr=err;return}
  db.SetMaxOpenConns(4);db.SetMaxIdleConns(2);db.SetConnMaxIdleTime(90*time.Second);db.SetConnMaxLifetime(10*time.Minute)
  singleton=&App{db:db,secure:os.Getenv("APP_COOKIE_INSECURE")!="true"}
 })
 return singleton,initErr
}
func jsonResponse(w http.ResponseWriter,status int,v any) {
 w.Header().Set("Content-Type","application/json; charset=utf-8")
 w.WriteHeader(status); _=json.NewEncoder(w).Encode(v)
}
func fail(w http.ResponseWriter,status int,message string) {jsonResponse(w,status,map[string]string{"error":message})}
func serverError(w http.ResponseWriter,e error) {log.Printf("backend error: %v",e);fail(w,500,"Terjadi kesalahan server")}
func readJSON(w http.ResponseWriter,r *http.Request,v any) bool {
 if !strings.HasPrefix(r.Header.Get("Content-Type"),"application/json") {fail(w,415,"Gunakan application/json");return false}
 r.Body=http.MaxBytesReader(w,r.Body,1<<20)
 dec:=json.NewDecoder(r.Body);dec.DisallowUnknownFields()
 if err:=dec.Decode(v);err!=nil {fail(w,400,"Data tidak valid");return false}
 var extra any
 if err:=dec.Decode(&extra);err!=io.EOF {fail(w,400,"Data tidak valid");return false}
 return true
}
func hash(s string) string {h:=sha256.Sum256([]byte(s));return hex.EncodeToString(h[:])}
func token() (string,error) {b:=make([]byte,32);_,e:=rand.Read(b);return hex.EncodeToString(b),e}
func clean(s string,max int) string {s=strings.TrimSpace(s);r:=[]rune(s);if len(r)>max {return string(r[:max])};return s}
func plate(s string) string {
 var b strings.Builder
 for _,r:=range strings.ToUpper(s){if (r>='A'&&r<='Z')||(r>='0'&&r<='9'){b.WriteRune(r)}}
 return b.String()
}
func validBranch(s string) bool {return s=="BM1"||s=="BM2"||s=="BM3"}
func branchFor(p Principal,requested string)(string,error){
 if p.Role=="staff" {if requested!=""&&requested!="all"&&requested!=p.Branch{return "",errors.New("Cabang tidak diizinkan")};return p.Branch,nil}
 if requested==""||requested=="all" {return "",nil}
 if !validBranch(requested){return "",errors.New("Cabang tidak valid")}
 return requested,nil
}
func (a *App) principal(r *http.Request)(Principal,error){
 var p Principal
 c,e:=r.Cookie("bm_session");if e!=nil || len(c.Value)!=64{return p,errors.New("no session")}
 e=a.db.QueryRowContext(r.Context(),`SELECT u.id,u.username,u.name,u.role,COALESCE(u.branch_code,'') FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.token_hash=$1 AND s.expires_at>now() AND u.active`,hash(c.Value)).Scan(&p.ID,&p.Username,&p.Name,&p.Role,&p.Branch)
 return p,e
}
func (a *App) cookie(w http.ResponseWriter,value string,maxAge int){
 http.SetCookie(w,&http.Cookie{Name:"bm_session",Value:value,Path:"/",HttpOnly:true,Secure:a.secure,SameSite:http.SameSiteStrictMode,MaxAge:maxAge})
}
func (a *App) login(w http.ResponseWriter,r *http.Request){
 var q struct{Username string `json:"username"`;Password string `json:"password"`}
 if !readJSON(w,r,&q){return}
 q.Username=strings.ToLower(clean(q.Username,80))
 if q.Username==""||len(q.Password)<1||len(q.Password)>72{fail(w,400,"Username atau password tidak valid");return}
 var attempts int
 e:=a.db.QueryRowContext(r.Context(),`INSERT INTO login_limits(login_key) VALUES($1)
 ON CONFLICT(login_key) DO UPDATE SET attempts=CASE WHEN login_limits.window_started_at<now()-interval '10 minutes' THEN 1 ELSE login_limits.attempts+1 END,
 window_started_at=CASE WHEN login_limits.window_started_at<now()-interval '10 minutes' THEN now() ELSE login_limits.window_started_at END RETURNING attempts`,hash(q.Username)).Scan(&attempts)
 if e!=nil{serverError(w,e);return}
 if attempts>10{fail(w,429,"Terlalu banyak percobaan. Coba lagi dalam 10 menit.");return}
 var p Principal;var ph string
 e=a.db.QueryRowContext(r.Context(),`SELECT id,username,name,role,COALESCE(branch_code,''),password_hash FROM users WHERE username=$1 AND active`,q.Username).Scan(&p.ID,&p.Username,&p.Name,&p.Role,&p.Branch,&ph)
 if e!=nil&&!errors.Is(e,sql.ErrNoRows){serverError(w,e);return}
 if e!=nil||bcrypt.CompareHashAndPassword([]byte(ph),[]byte(q.Password))!=nil{fail(w,401,"Username atau password salah");return}
 t,e:=token();if e!=nil{serverError(w,e);return}
 // Replace a previous browser session, if any.
 tx,e:=a.db.BeginTx(r.Context(),nil);if e!=nil{serverError(w,e);return};defer tx.Rollback()
 if c,err:=r.Cookie("bm_session");err==nil{if _,err=tx.ExecContext(r.Context(),"DELETE FROM sessions WHERE token_hash=$1",hash(c.Value));err!=nil{serverError(w,err);return}}
 if _,e=tx.ExecContext(r.Context(),`INSERT INTO sessions(token_hash,user_id,expires_at) VALUES($1,$2,now()+interval '8 hours')`,hash(t),p.ID);e!=nil{serverError(w,e);return}
 if _,e=tx.ExecContext(r.Context(),"DELETE FROM login_limits WHERE login_key=$1",hash(q.Username));e!=nil{serverError(w,e);return}
 if e=tx.Commit();e!=nil{serverError(w,e);return}
 a.cookie(w,t,28800);jsonResponse(w,200,p)
}
func (a *App) logout(w http.ResponseWriter,r *http.Request){
 if c,e:=r.Cookie("bm_session");e==nil{if _,e=a.db.ExecContext(r.Context(),"DELETE FROM sessions WHERE token_hash=$1",hash(c.Value));e!=nil{serverError(w,e);return}}
 a.cookie(w,"",-1);jsonResponse(w,200,map[string]bool{"ok":true})
}
func queryJSON(ctx context.Context,q interface{QueryRowContext(context.Context,string,...any)*sql.Row},w http.ResponseWriter,query string,args ...any){
 var b []byte
 if e:=q.QueryRowContext(ctx,query,args...).Scan(&b);e!=nil{serverError(w,e);return}
 jsonResponse(w,200,json.RawMessage(b))
}

func routeOf(r *http.Request) string {
 path:=strings.TrimPrefix(strings.Trim(r.URL.Path,"/"),"api/")
 if path=="index" || path=="index.go" {return r.URL.Query().Get("route")}
 return path
}
func (a *App) ServeHTTP(w http.ResponseWriter,r *http.Request){
 w.Header().Set("Cache-Control","no-store")
 w.Header().Set("X-Content-Type-Options","nosniff")
 w.Header().Set("Referrer-Policy","same-origin")
 route:=routeOf(r)
 if route=="health"&&r.Method==http.MethodGet {jsonResponse(w,200,map[string]string{"status":"ok","service":"bm-workshop"});return}
 if route=="reminder-dryrun"&&r.Method==http.MethodGet {
  expected:=os.Getenv("CRON_SECRET")
  auth:=strings.TrimPrefix(r.Header.Get("Authorization"),"Bearer ")
  if len(expected)<24||subtle.ConstantTimeCompare([]byte(auth),[]byte(expected))!=1{fail(w,401,"Unauthorized");return}
  a.dryRun(w,r,"");return
 }
 // Cookie-authenticated mutations are JSON-only and reject cross-site requests.
 if r.Method!="GET" && r.Method!="HEAD" {
  if r.Header.Get("Sec-Fetch-Site")=="cross-site" {fail(w,403,"Cross-site request denied");return}
  if origin:=r.Header.Get("Origin");origin!="" {
   trusted:="https://"+r.Host
   if !a.secure {trusted="http://"+r.Host}
   if origin!=trusted {fail(w,403,"Origin tidak diizinkan");return}
  }
 }
 if route=="login"&&r.Method=="POST" {a.login(w,r);return}
 if route=="logout"&&r.Method=="POST" {if !strings.HasPrefix(r.Header.Get("Content-Type"),"application/json"){fail(w,415,"Gunakan application/json");return};a.logout(w,r);return}
 p,e:=a.principal(r);if e!=nil{if errors.Is(e,sql.ErrNoRows)||e.Error()=="no session"{fail(w,401,"Silakan login")}else{serverError(w,e)};return}
 b,e:=branchFor(p,r.URL.Query().Get("branch"));if e!=nil{fail(w,403,e.Error());return}
 if r.Method=="GET" {
  switch route {
  case "me":jsonResponse(w,200,p)
  case "catalog":a.catalog(w,r)
  case "dashboard":a.dashboard(w,r,b)
  case "sales":a.salesList(w,r,b)
  case "customers":a.customers(w,r)
  case "technicians":a.technicians(w,r,b)
  case "po":a.po(w,r,b)
  case "suppliers":a.suppliers(w,r)
  case "receipts":a.receipts(w,r,b)
  case "returns":a.returns(w,r,b)
  case "reminders":a.reminders(w,r,b)
  case "reports":a.reports(w,r,b)
  case "payables":a.payables(w,r,b)
  case "performance":a.performance(w,r,b)
  case "spk":a.printSPK(w,r,b)
  case "report-print":a.printReport(w,r,b)
  default:fail(w,404,"Endpoint tidak ditemukan")
  }
  return
 }
 if r.Method=="POST" {
  if p.Role!="staff"{fail(w,403,"Owner hanya dapat monitoring");return}
  switch route {
  case "sales":a.createSale(w,r,p)
  case "receipts":a.createReceipt(w,r,p)
  case "returns":a.createReturn(w,r,p)
  case "reminders":a.dryRun(w,r,b)
  default:fail(w,404,"Endpoint tidak ditemukan")
  };return
 }
 fail(w,405,"Metode tidak diizinkan")
}
func requireID(n int64) error {if n<=0{return fmt.Errorf("ID tidak valid")};return nil}
