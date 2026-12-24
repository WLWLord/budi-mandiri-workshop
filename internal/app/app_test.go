package app

import (
 "testing"
 "strings"
)
func TestBranchAuthorization(t *testing.T){
 cases:=[]struct{p Principal;requested,want string;err bool}{
 {Principal{Role:"staff",Branch:"BM2"},"all","BM2",false},
 {Principal{Role:"staff",Branch:"BM2"},"BM1","",true},
 {Principal{Role:"owner"},"all","",false},
 {Principal{Role:"owner"},"BM3","BM3",false},
 {Principal{Role:"owner"},"BM4","",true},
 }
 for _,c:=range cases {got,err:=branchFor(c.p,c.requested);if got!=c.want||(err!=nil)!=c.err{t.Errorf("branchFor(%v,%q) = %q, %v",c.p,c.requested,got,err)}}
}
func TestSaleValidation(t *testing.T){
 q:=saleInput{RequestKey:"12345678",CustomerName:"Demo",PaymentMethod:"cash",Items:[]lineInput{{ProductID:1,Qty:2}}}
 if !validSaleInput(q){t.Fatal("valid sale rejected")};q.Items[0].Qty=-1;if validSaleInput(q){t.Fatal("negative qty accepted")}
}
func TestPDF(t *testing.T){
 b:=string(makePDF("SPK",[]string{"Demo (test)","Rp 1000"}))
 if !strings.HasPrefix(b,"%PDF-1.4")||!strings.Contains(b,"xref")||!strings.Contains(b,"Demo \\(test\\)")||!strings.HasSuffix(b,"%%EOF\n"){t.Fatal("PDF invalid")}
}
