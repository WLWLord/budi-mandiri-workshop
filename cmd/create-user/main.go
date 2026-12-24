package main
import(
 "context"
 "database/sql"
 "flag"
 "fmt"
 "log"
 "os"
 "strings"
 "time"
 _ "github.com/jackc/pgx/v5/stdlib"
 "golang.org/x/crypto/bcrypt"
)
func main(){
 username:=flag.String("username","","unique account username")
 name:=flag.String("name","","display name")
 role:=flag.String("role","staff","staff or owner")
 branch:=flag.String("branch","","BM1, BM2 or BM3 (owner: empty)")
 flag.Parse()
 password:=os.Getenv("NEW_USER_PASSWORD")
 if len(password)<12||len(password)>72{log.Fatal("Set NEW_USER_PASSWORD (12-72 bytes), never commit it.")}
 if strings.TrimSpace(*username)==""||strings.TrimSpace(*name)==""{log.Fatal("username and name required")}
 if (*role=="staff"&&*branch!="BM1"&&*branch!="BM2"&&*branch!="BM3")||(*role=="owner"&&*branch!="")||(*role!="staff"&&*role!="owner"){log.Fatal("invalid role/branch combination")}
 h,e:=bcrypt.GenerateFromPassword([]byte(password),12);if e!=nil{log.Fatal(e)}
 url:=os.Getenv("DATABASE_URL");if url==""{log.Fatal("DATABASE_URL required")}
 db,e:=sql.Open("pgx",url);if e!=nil{log.Fatal(e)};defer db.Close()
 ctx,cancel:=context.WithTimeout(context.Background(),15*time.Second);defer cancel()
 _,e=db.ExecContext(ctx,"INSERT INTO users(username,name,role,branch_code,password_hash) VALUES($1,$2,$3,NULLIF($4,''),$5)",strings.ToLower(strings.TrimSpace(*username)),*name,*role,*branch,string(h))
 if e!=nil{log.Fatal(e)}
 fmt.Println("Account created; password was not saved to the source code.")
}
