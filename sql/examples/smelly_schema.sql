-- Intentionally Flawed SaaS / E-Commerce Schema (SQLite 3.x)
-- Contains exact documented smells detected by pgdoctor SQLite diagnostics:
--   1. Missing FK indexes: orders(customer_id), order_items(product_id), invoices(order_id)
--   2. Missing PKs: session_events, legacy_audit
--   3. Redundant indexes:
--        - idx_customers_email_dup (exact duplicate of UNIQUE constraint on customers.email)
--        - idx_orders_status (prefix-shadowed by idx_orders_status_ordered_at)
--   4. Unconstrained TEXT dates:
--        - customers.signup_date
--        - orders.shipped_at
--        - legacy_audit.event_time

CREATE TABLE customers (
    id INTEGER PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    full_name TEXT NOT NULL,
    signup_date TEXT NOT NULL,
    created_at TEXT NOT NULL CHECK (
        created_at GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z'
    )
);

-- Exact duplicate of UNIQUE autoindex on customers(email).
CREATE INDEX idx_customers_email_dup ON customers (email);

CREATE TABLE products (
    id INTEGER PRIMARY KEY,
    sku TEXT NOT NULL UNIQUE,
    title TEXT NOT NULL,
    unit_price_cents INTEGER NOT NULL
);

CREATE TABLE orders (
    id INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    status TEXT NOT NULL,
    ordered_at TEXT NOT NULL CHECK (
        ordered_at GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z'
    ),
    shipped_at TEXT,
    FOREIGN KEY (customer_id) REFERENCES customers (id)
);

-- Prefix-shadowed by idx_orders_status_ordered_at.
CREATE INDEX idx_orders_status ON orders (status);
CREATE INDEX idx_orders_status_ordered_at ON orders (status, ordered_at);

CREATE TABLE order_items (
    order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    quantity INTEGER NOT NULL,
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id) REFERENCES orders (id),
    FOREIGN KEY (product_id) REFERENCES products (id)
);

CREATE TABLE invoices (
    id INTEGER PRIMARY KEY,
    order_id INTEGER NOT NULL,
    amount_cents INTEGER NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders (id)
);

-- Missing PRIMARY KEY.
CREATE TABLE session_events (
    session_token TEXT NOT NULL,
    event_name TEXT NOT NULL,
    payload TEXT
);

-- Missing PRIMARY KEY + unconstrained TEXT date column.
CREATE TABLE legacy_audit (
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    event_time TEXT NOT NULL
);
