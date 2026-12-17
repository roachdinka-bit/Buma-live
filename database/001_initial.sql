BEGIN;
CREATE TABLE accounts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 email text NOT NULL UNIQUE CHECK (email = lower(email)),
 password_hash text NOT NULL,
 role text NOT NULL DEFAULT 'buyer' CHECK(role IN ('buyer','seller','admin')),
 approved boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE products (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 seller_id uuid NOT NULL REFERENCES accounts(id),
 name text NOT NULL CHECK(length(name) BETWEEN 1 AND 200),
 price_mnt integer NOT NULL CHECK(price_mnt > 0),
 stock integer NOT NULL CHECK(stock >= 0),
 active boolean NOT NULL DEFAULT false,
 UNIQUE(id,seller_id)
);
CREATE TABLE live_rooms (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 seller_id uuid NOT NULL REFERENCES accounts(id),
 title text NOT NULL CHECK(length(title) BETWEEN 1 AND 200),
 status text NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','live','ended')),
 pinned_product_id uuid,
 FOREIGN KEY(pinned_product_id,seller_id) REFERENCES products(id,seller_id)
);
CREATE TABLE orders (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 buyer_id uuid NOT NULL REFERENCES accounts(id),
 idempotency_key text NOT NULL,
 total_mnt bigint NOT NULL CHECK(total_mnt > 0),
 status text NOT NULL DEFAULT 'pending_payment' CHECK(status IN ('pending_payment','paid','cancelled','fulfilled')),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(buyer_id,idempotency_key)
);
CREATE TABLE order_items (
 order_id uuid NOT NULL REFERENCES orders(id),
 product_id uuid NOT NULL REFERENCES products(id),
 quantity integer NOT NULL CHECK(quantity BETWEEN 1 AND 100),
 unit_price_mnt integer NOT NULL CHECK(unit_price_mnt > 0),
 PRIMARY KEY(order_id,product_id)
);
CREATE INDEX products_active_idx ON products(active);
CREATE INDEX live_rooms_status_idx ON live_rooms(status);
COMMIT;
