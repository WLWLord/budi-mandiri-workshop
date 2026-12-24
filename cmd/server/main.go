// Local/native EC2 entrypoint, using the same domain modules as Vercel.
package main
import(
 "bm-workshop/internal/app"
 "log"
 "net/http"
 "os"
 "time"
)
func main(){
 a,err:=app.Default();if err!=nil{log.Fatal(err)}
 port:=os.Getenv("PORT");if port==""{port="8080"}
 mux:=http.NewServeMux()
 mux.Handle("/api/",a)
 mux.Handle("/",http.FileServer(http.Dir("frontend/build/web")))
 srv:=&http.Server{Addr:":"+port,Handler:mux,ReadHeaderTimeout:5*time.Second,ReadTimeout:20*time.Second,WriteTimeout:60*time.Second,IdleTimeout:60*time.Second}
 log.Printf("BM Workshop listening on :%s",port)
 log.Fatal(srv.ListenAndServe())
}
