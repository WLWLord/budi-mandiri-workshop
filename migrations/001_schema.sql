BEGIN;
CREATE TABLE branches (
 code text PRIMARY KEY CHECK (code IN ('BM1','BM2','BM3')),
 name text NOT NULL
);
INSERT INTO branches VALUES ('BM1','BM1'),('BM2','BM2'),('BM3','BM3');
CREATE TABLE users (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 username text UNIQUE NOT NULL,
 password_hash text NOT NULL,
 name text NOT NULL,
 role text NOT NULL CHECK (role IN ('staff','owner')),
 branch_code text REFERENCES branches(code),
 active boolean NOT NULL DEFAULT true,
 CHECK ((role='staff' AND branch_code IS NOT NULL) OR (role='owner' AND branch_code IS NULL))
);
CREATE TABLE sessions (
 token_hash text PRIMARY KEY,
 user_id bigint NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 expires_at timestamptz NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX sessions_expires_idx ON sessions(expires_at);
CREATE TABLE login_limits (
 login_key text PRIMARY KEY,
 window_started_at timestamptz NOT NULL DEFAULT now(),
 attempts integer NOT NULL DEFAULT 1
);
CREATE TABLE products (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 sku text UNIQUE NOT NULL,
 item_name text NOT NULL,
 category text NOT NULL,
 brand text NOT NULL DEFAULT '',
 kind text NOT NULL CHECK (kind IN ('part','service')),
 unit text NOT NULL DEFAULT 'PCS',
 price_customer bigint NOT NULL CHECK (price_customer>=0),
 price_wholesale bigint NOT NULL DEFAULT 0 CHECK (price_wholesale>=0),
 cost bigint NOT NULL DEFAULT 0 CHECK (cost>=0),
 location text NOT NULL DEFAULT '',
 is_oil_service boolean NOT NULL DEFAULT false,
 active boolean NOT NULL DEFAULT true
);
CREATE TABLE stocks (
 product_id bigint NOT NULL REFERENCES products(id),
 branch_code text NOT NULL REFERENCES branches(code),
 qty integer NOT NULL DEFAULT 0 CHECK (qty>=0),
 PRIMARY KEY(product_id,branch_code)
);
CREATE TABLE customers (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 name text NOT NULL,
 phone text UNIQUE,
 whatsapp_opt_in boolean NOT NULL DEFAULT false
);
CREATE TABLE vehicles (
 plate_normalized text PRIMARY KEY,
 plate_display text NOT NULL,
 model text NOT NULL DEFAULT '',
 customer_id bigint REFERENCES customers(id)
);
CREATE TABLE suppliers (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 name text NOT NULL UNIQUE
);
CREATE TABLE technicians (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 branch_code text NOT NULL REFERENCES branches(code),
 name text NOT NULL,
 active boolean NOT NULL DEFAULT true,
 UNIQUE(branch_code,name)
);
CREATE TABLE purchase_orders (
 po_no text PRIMARY KEY,
 branch_code text NOT NULL REFERENCES branches(code),
 supplier_id bigint NOT NULL REFERENCES suppliers(id),
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE po_lines (
 po_no text NOT NULL REFERENCES purchase_orders(po_no),
 product_id bigint NOT NULL REFERENCES products(id),
 ordered_qty integer NOT NULL CHECK(ordered_qty>0),
 received_qty integer NOT NULL DEFAULT 0 CHECK(received_qty>=0 AND received_qty<=ordered_qty),
 unit_cost bigint NOT NULL CHECK(unit_cost>=0),
 PRIMARY KEY(po_no,product_id)
);
CREATE TABLE stock_receipts (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 branch_code text NOT NULL REFERENCES branches(code),
 po_no text NOT NULL REFERENCES purchase_orders(po_no),
 product_id bigint NOT NULL REFERENCES products(id),
 qty integer NOT NULL CHECK(qty>0),
 delivery_no text NOT NULL,
 received_by bigint NOT NULL REFERENCES users(id),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(branch_code,po_no,product_id,delivery_no)
);
CREATE TABLE stock_returns (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 branch_code text NOT NULL REFERENCES branches(code),
 product_id bigint NOT NULL REFERENCES products(id),
 supplier_id bigint NOT NULL REFERENCES suppliers(id),
 qty integer NOT NULL CHECK(qty>0),
 reason text NOT NULL,
 ref_no text NOT NULL,
 created_by bigint NOT NULL REFERENCES users(id),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(branch_code,ref_no,product_id)
);
CREATE TABLE sales (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 branch_code text NOT NULL REFERENCES branches(code),
 created_by bigint REFERENCES users(id),
 customer_id bigint NOT NULL REFERENCES customers(id),
 customer_name text NOT NULL,
 vehicle_plate text NOT NULL DEFAULT '',
 plate_normalized text REFERENCES vehicles(plate_normalized),
 vehicle_model text NOT NULL DEFAULT '',
 sold_at timestamptz NOT NULL DEFAULT now(),
 payment_method text NOT NULL CHECK(payment_method IN ('cash','cashless','transfer','tempo')),
 gross bigint NOT NULL DEFAULT 0 CHECK(gross>=0),
 discount bigint NOT NULL DEFAULT 0 CHECK(discount>=0 AND discount<=gross),
 total bigint GENERATED ALWAYS AS (gross-discount) STORED,
 paid bigint NOT NULL DEFAULT 0 CHECK(paid>=0 AND paid<=gross-discount),
 due_on date,
 notes text NOT NULL DEFAULT '',
 request_key text NOT NULL,
 CHECK(paid=gross-discount OR due_on IS NOT NULL),
 UNIQUE(branch_code,request_key)
);
CREATE INDEX sales_branch_date_idx ON sales(branch_code,sold_at);
CREATE INDEX sales_plate_date_idx ON sales(plate_normalized,sold_at DESC);
CREATE TABLE sale_items (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 sale_id bigint NOT NULL REFERENCES sales(id) ON DELETE RESTRICT,
 product_id bigint NOT NULL REFERENCES products(id),
 item_name text NOT NULL,
 qty integer NOT NULL CHECK(qty>0),
 unit_price bigint NOT NULL CHECK(unit_price>=0),
 unit_cost bigint NOT NULL CHECK(unit_cost>=0),
 technician_id bigint REFERENCES technicians(id),
 is_oil_service boolean NOT NULL DEFAULT false
);
CREATE INDEX sale_items_sale_idx ON sale_items(sale_id);
CREATE TABLE reminder_log (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 sale_id bigint NOT NULL REFERENCES sales(id),
 plate_normalized text NOT NULL REFERENCES vehicles(plate_normalized),
 due_on date NOT NULL,
 status text NOT NULL CHECK(status IN ('dry_run','pending','sent','failed')),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(sale_id,due_on,status)
);
COMMIT;
