-- Seed data for clean_schema.sql (and schema_sqlite.sql).

INSERT INTO organizations (id, slug, name, plan_tier, created_at) VALUES
    (1, 'acme-labs', 'Acme Labs', 'enterprise', '2026-01-05T09:00:00Z'),
    (2, 'northwind', 'Northwind Studio', 'pro', '2026-02-10T12:30:00Z');

INSERT INTO customers (id, organization_id, email, full_name, signup_date, created_at) VALUES
    (101, 1, 'ada@acme.example', 'Ada Lovelace', '2026-01-06', '2026-01-06T10:15:00Z'),
    (102, 1, 'grace@acme.example', 'Grace Hopper', '2026-01-12', '2026-01-12T14:20:00Z'),
    (103, 2, 'linus@northwind.example', 'Linus Example', '2026-02-14', '2026-02-14T08:45:00Z');

INSERT INTO products (id, sku, title, unit_price_cents, is_active) VALUES
    (1001, 'PLAN-PRO', 'Pro Annual Seat', 24000, 1),
    (1002, 'ADDON-AUDIT', 'Audit Log Retention Pack', 9000, 1),
    (1003, 'PLAN-LEGACY', 'Legacy Starter Seat', 12000, 0);

INSERT INTO orders (id, customer_id, status, total_cents, ordered_at, shipped_at) VALUES
    (5001, 101, 'shipped', 33000, '2026-03-01T11:00:00Z', '2026-03-01T15:00:00Z'),
    (5002, 102, 'paid', 24000, '2026-03-02T09:30:00Z', NULL),
    (5003, 103, 'pending', 9000, '2026-03-03T16:10:00Z', NULL);

INSERT INTO order_items (order_id, product_id, quantity, unit_price_cents) VALUES
    (5001, 1001, 1, 24000),
    (5001, 1002, 1, 9000),
    (5002, 1001, 1, 24000),
    (5003, 1002, 1, 9000);

INSERT INTO invoices (id, order_id, amount_cents, issued_at) VALUES
    (9001, 5001, 33000, '2026-03-01T11:05:00Z'),
    (9002, 5002, 24000, '2026-03-02T09:35:00Z');
