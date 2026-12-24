-- SYNTHETIC data only. Run once on a new TEST database.
BEGIN;
INSERT INTO products(sku,item_name,category,brand,kind,price_customer,price_wholesale,cost,location,is_oil_service) VALUES
('TST-AF-01','AIR FILTER SIGRA / CALYA 1.2','FILTER','SAKURA','part',65000,57000,45000,'Gudang A-03',false),
('TST-OS-20','21W 12V OSRAM T20 BOHLAM','LAMPU','OSRAM','part',45000,39000,28000,'Etalase E-02',false),
('TST-BR-01','KAMPAS REM DEPAN AVANZA / XENIA','BRAKE','DEMO','part',185000,165000,120000,'Gudang B-11',false),
('TST-OS-11','55W 12V H11 OSRAM HALOGEN STD','HALOGEN','OSRAM','part',65000,58000,45000,'Rak A-02',false),
('TST-COOL','AIR COOLANT SAKURA 0.5L','CAIRAN PENDINGIN','SAKURA','part',55000,46500,34000,'Rak C-11',false),
('TST-T10','W5W 12V 5W OSRAM T10','BOHLAM','OSRAM','part',20000,15000,10000,'Rak A-05',false),
('TST-JSP','JASA SPOORING 3D + BALANCING 4 RODA','JASA','','service',175000,175000,0,'',false),
('TST-JOL','JASA GANTI OLI','JASA','','service',35000,35000,0,'',true),
('TST-WIP','WIPER FLUID','AKSESORIS','DEMO','part',20000,18000,12000,'Rak D-01',false);
INSERT INTO stocks(product_id,branch_code,qty)
SELECT p.id,b.code,CASE p.sku
 WHEN 'TST-AF-01' THEN CASE b.code WHEN 'BM1' THEN 6 WHEN 'BM2' THEN 4 ELSE 0 END
 WHEN 'TST-OS-20' THEN CASE b.code WHEN 'BM1' THEN 2 ELSE 0 END
 WHEN 'TST-BR-01' THEN 0 WHEN 'TST-COOL' THEN 0
 ELSE CASE b.code WHEN 'BM1' THEN 10 WHEN 'BM2' THEN 6 ELSE 8 END END
FROM products p CROSS JOIN branches b WHERE p.kind='part';
INSERT INTO suppliers(name) VALUES ('Pemasok Demo');
INSERT INTO technicians(branch_code,name)
SELECT code,'Teknisi Demo '||code FROM branches;
INSERT INTO purchase_orders(po_no,branch_code,supplier_id)
SELECT 'PO-DEMO-'||b.code,b.code,s.id FROM branches b CROSS JOIN suppliers s WHERE s.name='Pemasok Demo';
INSERT INTO po_lines(po_no,product_id,ordered_qty,unit_cost)
SELECT po.po_no,p.id,20,p.cost FROM purchase_orders po CROSS JOIN products p WHERE p.sku='TST-AF-01';
INSERT INTO customers(name,phone,whatsapp_opt_in) VALUES ('Pelanggan Demo A',NULL,false),('Pelanggan Demo B',NULL,false);
INSERT INTO vehicles(plate_normalized,plate_display,model,customer_id)
SELECT 'DEMO001','DEMO 001','Mobil Demo',id FROM customers WHERE name='Pelanggan Demo A';
INSERT INTO sales(branch_code,customer_id,customer_name,vehicle_plate,plate_normalized,vehicle_model,sold_at,payment_method,gross,paid,request_key)
SELECT 'BM1',id,name,'DEMO 001','DEMO001','Mobil Demo',now()-interval '6 months 1 day','cash',35000,35000,'demo-oil-old' FROM customers WHERE name='Pelanggan Demo A';
INSERT INTO sale_items(sale_id,product_id,item_name,qty,unit_price,unit_cost,is_oil_service)
SELECT s.id,p.id,p.item_name,1,p.price_customer,p.cost,true FROM sales s CROSS JOIN products p WHERE s.request_key='demo-oil-old' AND p.sku='TST-JOL';
INSERT INTO sales(branch_code,customer_id,customer_name,vehicle_plate,vehicle_model,payment_method,gross,paid,request_key)
SELECT 'BM1',id,name,'DEMO 002','Mobil Demo','cashless',175000,175000,'demo-sale-a' FROM customers WHERE name='Pelanggan Demo B';
INSERT INTO sale_items(sale_id,product_id,item_name,qty,unit_price,unit_cost,is_oil_service)
SELECT s.id,p.id,p.item_name,1,p.price_customer,p.cost,false FROM sales s CROSS JOIN products p WHERE s.request_key='demo-sale-a' AND p.sku='TST-JSP';
INSERT INTO sales(branch_code,customer_id,customer_name,vehicle_plate,vehicle_model,payment_method,gross,paid,due_on,request_key)
SELECT 'BM2',id,name,'DEMO 003','Mobil Demo','tempo',35000,0,current_date+14,'demo-sale-b' FROM customers WHERE name='Pelanggan Demo B';
INSERT INTO sale_items(sale_id,product_id,item_name,qty,unit_price,unit_cost,is_oil_service)
SELECT s.id,p.id,p.item_name,1,p.price_customer,p.cost,true FROM sales s CROSS JOIN products p WHERE s.request_key='demo-sale-b' AND p.sku='TST-JOL';
COMMIT;
