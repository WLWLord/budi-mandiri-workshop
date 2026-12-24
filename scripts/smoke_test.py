"""Integration test against an isolated database seeded with 002_demo.sql."""
import json, os, urllib.request, urllib.error, http.cookiejar, time
BASE = os.environ.get("BASE_URL", "http://127.0.0.1:8080")
PASSWORD = os.environ["SMOKE_PASSWORD"]

def client():
    return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

def call(c, path, data=None, expected=200, raw=False):
    body = None if data is None else json.dumps(data).encode()
    req = urllib.request.Request(BASE + "/api/" + path, data=body,
        headers={"Content-Type": "application/json"} if body is not None else {})
    try:
        with c.open(req, timeout=15) as r:
            status, result = r.status, r.read()
    except urllib.error.HTTPError as e:
        status, result = e.code, e.read()
    assert status == expected, (path, status, result[:240], expected)
    return result if raw else json.loads(result)

for _ in range(30):
    try:
        call(client(), "health")
        break
    except Exception:
        time.sleep(1)
else:
    raise RuntimeError("Go server did not start")

staff1, staff2, staff3, owner = (client() for _ in range(4))
for c, name in ((staff1, "demo-bm1"), (staff2,"demo-bm2"),(staff3,"demo-bm3"),(owner,"demo-owner")):
    user=call(c,"login",{"username":name,"password":PASSWORD})
    print("Authenticated role",user["role"],user["branch"])
call(client(),"catalog",expected=401)
call(staff1,"sales?branch=BM2",expected=403)
assert call(staff1,"me")["branch"]=="BM1"
assert call(staff2,"me")["branch"]=="BM2"
assert call(staff3,"me")["branch"]=="BM3"

def stock(c):
    return next(p for p in call(c,"catalog") if p["sku"]=="TST-AF-01")

before=stock(staff1)
assert before["bm1"]==6 and before["bm2"]==4
product=before["id"]
sale={"request_key":"smoke-sale-idempotent","customer_name":"Smoke Test","phone":"","whatsapp_opt_in":False,"vehicle_plate":"DEMO 999","vehicle_model":"Mobil Demo","payment_method":"cash","discount":0,"paid":65000,"due_on":"","notes":"Test otomatis","items":[{"product_id":product,"qty":1,"technician_id":0}]}
s=call(staff1,"sales",sale,expected=201)
assert stock(staff2)["bm1"]==5, "Cross-branch stock not updated"
assert call(staff1,"sales",sale)["id"]==s["id"], "Idempotency failed"
assert stock(staff1)["bm1"]==5, "Duplicate deducted stock"
assert s["id"] in [v["id"] for v in call(owner,"sales?branch=all")]
assert s["id"] not in [v["id"] for v in call(staff2,"sales")]
oversale={**sale,"request_key":"smoke-oversale","items":[{"product_id":product,"qty":100,"technician_id":0}]}
call(staff1,"sales",oversale,expected=409)
assert stock(staff1)["bm1"]==5
call(owner,"sales",sale,expected=403)
call(staff1,"receipts",{"po_no":"PO-DEMO-BM2","product_id":product,"qty":1,"delivery_no":"SJ-WRONG"},expected=409)
call(staff1,"receipts",{"po_no":"PO-DEMO-BM1","product_id":product,"qty":4,"delivery_no":"SJ-SMOKE"},expected=201)
assert stock(staff3)["bm1"]==9
call(staff1,"receipts",{"po_no":"PO-DEMO-BM1","product_id":product,"qty":100,"delivery_no":"SJ-OVER"},expected=409)
supplier=call(staff1,"suppliers")[0]["id"]
call(staff1,"returns",{"supplier_id":supplier,"product_id":product,"qty":2,"reason":"Retur dummy","ref_no":"RET-SMOKE"},expected=201)
assert stock(staff3)["bm1"]==7
assert call(staff1,"spk?id="+str(s["id"]),raw=True).startswith(b"%PDF")
call(staff2,"spk?id="+str(s["id"]),expected=404)
assert call(owner,"report-print?branch=all",raw=True).startswith(b"%PDF")
assert call(staff1,"reminders",{})["mode"]=="dry_run"
call(staff1,"logout",{})
call(staff1,"me",expected=401)
print("PASS: RBAC, stock concurrency protections, idempotency, PO, returns, PDF, reminder dry run")
