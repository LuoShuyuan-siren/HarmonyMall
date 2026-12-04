export const SCHEMA_VERSION: number = 3;
export const CREATE_SCHEMA: string[] = [
  "CREATE TABLE categories (id TEXT PRIMARY KEY NOT NULL,name TEXT NOT NULL,sort_order INTEGER NOT NULL)",
  "CREATE TABLE products (id TEXT PRIMARY KEY NOT NULL,category_id TEXT NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,name TEXT NOT NULL,description TEXT NOT NULL,price_cents INTEGER NOT NULL CHECK(price_cents BETWEEN 0 AND 9007199254740991),image_key TEXT NOT NULL,is_active INTEGER NOT NULL CHECK(is_active IN (0,1)),sort_order INTEGER NOT NULL,updated_at INTEGER NOT NULL)",
  "CREATE TABLE users (id TEXT PRIMARY KEY NOT NULL,username TEXT NOT NULL UNIQUE,display_name TEXT NOT NULL,created_at INTEGER NOT NULL,updated_at INTEGER NOT NULL)",
  "CREATE TABLE user_credentials (user_id TEXT PRIMARY KEY NOT NULL REFERENCES users(id) ON DELETE CASCADE,password_hash TEXT NOT NULL,salt TEXT NOT NULL,kdf TEXT NOT NULL,iterations INTEGER NOT NULL CHECK(iterations>0))",
  "CREATE TABLE addresses (id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,recipient TEXT NOT NULL,phone TEXT NOT NULL,region TEXT NOT NULL,detail TEXT NOT NULL,is_default INTEGER NOT NULL CHECK(is_default IN (0,1)),created_at INTEGER NOT NULL,updated_at INTEGER NOT NULL)",
  "CREATE TABLE cart_items (id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,product_id TEXT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,quantity INTEGER NOT NULL CHECK(quantity BETWEEN 1 AND 99),selected INTEGER NOT NULL CHECK(selected IN (0,1)),created_at INTEGER NOT NULL,updated_at INTEGER NOT NULL,UNIQUE(user_id,product_id))",
  "CREATE TABLE favorites (user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,product_id TEXT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,created_at INTEGER NOT NULL,PRIMARY KEY(user_id,product_id))",
  "CREATE TABLE budgets (user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,month TEXT NOT NULL CHECK(month GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]' AND substr(month,6,2) BETWEEN '01' AND '12'),limit_cents INTEGER NOT NULL CHECK(limit_cents BETWEEN 0 AND 9007199254740991),updated_at INTEGER NOT NULL,PRIMARY KEY(user_id,month))",
  "CREATE TABLE orders (id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,status TEXT NOT NULL CHECK(status IN ('PENDING_PAYMENT','PAID','CANCELLED')),total_cents INTEGER NOT NULL CHECK(total_cents BETWEEN 0 AND 9007199254740991),recipient_snapshot TEXT NOT NULL,phone_snapshot TEXT NOT NULL,region_snapshot TEXT NOT NULL,detail_snapshot TEXT NOT NULL,client_request_id TEXT NOT NULL,created_at INTEGER NOT NULL CHECK(created_at>=0),paid_at INTEGER,cancelled_at INTEGER,UNIQUE(user_id,client_request_id),CHECK((status='PENDING_PAYMENT' AND paid_at IS NULL AND cancelled_at IS NULL) OR (status='PAID' AND paid_at>=created_at AND paid_at IS NOT NULL AND cancelled_at IS NULL) OR (status='CANCELLED' AND cancelled_at>=created_at AND cancelled_at IS NOT NULL AND paid_at IS NULL)))",
  "CREATE TABLE order_items (id TEXT PRIMARY KEY NOT NULL,order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,product_id TEXT NOT NULL,product_name_snapshot TEXT NOT NULL,category_id_snapshot TEXT NOT NULL,category_name_snapshot TEXT NOT NULL,image_key_snapshot TEXT NOT NULL,unit_price_cents INTEGER NOT NULL CHECK(unit_price_cents BETWEEN 0 AND 9007199254740991),quantity INTEGER NOT NULL CHECK(quantity BETWEEN 1 AND 99),line_total_cents INTEGER NOT NULL CHECK(line_total_cents BETWEEN 0 AND 9007199254740991 AND line_total_cents=unit_price_cents*quantity))",
  "CREATE INDEX idx_0 ON products(category_id,is_active,sort_order,id)",
  "CREATE INDEX idx_1 ON products(is_active,price_cents,id)",
  "CREATE INDEX idx_2 ON addresses(user_id,is_default)",
  "CREATE INDEX idx_3 ON cart_items(user_id,selected)",
  "CREATE INDEX idx_4 ON favorites(user_id,created_at)",
  "CREATE INDEX idx_5 ON orders(user_id,status,paid_at)",
  "CREATE INDEX idx_6 ON orders(user_id,created_at,id)",
  "CREATE INDEX idx_7 ON order_items(order_id)",
  "CREATE UNIQUE INDEX one_default_address ON addresses(user_id) WHERE is_default=1",
  "CREATE TABLE coupons (id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,order_id TEXT NOT NULL UNIQUE REFERENCES orders(id) ON DELETE RESTRICT,amount_cents INTEGER NOT NULL CHECK(amount_cents IN (50,100,200,500,1000,2000,5000,9900)),created_at INTEGER NOT NULL)",
  "CREATE TABLE payments (order_id TEXT PRIMARY KEY NOT NULL REFERENCES orders(id),user_id TEXT NOT NULL REFERENCES users(id),coupon_id TEXT UNIQUE REFERENCES coupons(id),method TEXT NOT NULL,discount_cents INTEGER NOT NULL,paid_cents INTEGER NOT NULL,created_at INTEGER NOT NULL)",
  "CREATE TABLE payment_items (item_id TEXT PRIMARY KEY NOT NULL REFERENCES order_items(id),paid_cents INTEGER NOT NULL CHECK(paid_cents>=0))"
];

export const COUPON_SCHEMA: string = 'CREATE TABLE coupons (id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,order_id TEXT NOT NULL UNIQUE REFERENCES orders(id) ON DELETE RESTRICT,amount_cents INTEGER NOT NULL CHECK(amount_cents IN (50,100,200,500,1000,2000,5000,9900)),created_at INTEGER NOT NULL)';

export const PAYMENT_SCHEMA: string[] = ["CREATE TABLE payments (order_id TEXT PRIMARY KEY NOT NULL REFERENCES orders(id),user_id TEXT NOT NULL REFERENCES users(id),coupon_id TEXT UNIQUE REFERENCES coupons(id),method TEXT NOT NULL,discount_cents INTEGER NOT NULL,paid_cents INTEGER NOT NULL,created_at INTEGER NOT NULL)", "CREATE TABLE payment_items (item_id TEXT PRIMARY KEY NOT NULL REFERENCES order_items(id),paid_cents INTEGER NOT NULL CHECK(paid_cents>=0))"];
