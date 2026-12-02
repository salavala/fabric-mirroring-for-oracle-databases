-- Initial load: 10 customers, 5 products, 50 orders. Run as DEMO against FREEPDB1 BEFORE creating the mirror.
WHENEVER SQLERROR EXIT FAILURE

INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (1,  'Contoso Bank',        'Enterprise', 'United States');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (2,  'Fabrikam Credit',     'Mid-Market', 'Canada');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (3,  'Northwind Lending',   'Enterprise', 'United Kingdom');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (4,  'Adventure Trust',     'SMB',        'Australia');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (5,  'Tailspin Financial',  'Mid-Market', 'Germany');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (6,  'Woodgrove Capital',   'Enterprise', 'United States');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (7,  'Litware Savings',     'SMB',        'Ireland');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (8,  'Proseware Mutual',    'Mid-Market', 'France');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (9,  'Lucerne Bancorp',     'Enterprise', 'Switzerland');
INSERT INTO demo.customers (customer_id, customer_name, segment, country) VALUES (10, 'Wingtip Payments',    'SMB',        'Singapore');

INSERT INTO demo.products (product_id, product_name, category, list_price) VALUES (1, 'Loan Origination Suite', 'Lending',  25000);
INSERT INTO demo.products (product_id, product_name, category, list_price) VALUES (2, 'Payments Hub',          'Payments', 18000);
INSERT INTO demo.products (product_id, product_name, category, list_price) VALUES (3, 'Treasury Analytics',    'Treasury', 12000);
INSERT INTO demo.products (product_id, product_name, category, list_price) VALUES (4, 'Risk Engine',           'Risk',     30000);
INSERT INTO demo.products (product_id, product_name, category, list_price) VALUES (5, 'Digital Onboarding',    'Retail',    9000);

-- 50 deterministic orders spread across customers and products
INSERT INTO demo.orders (order_id, customer_id, product_id, quantity, amount, status, order_date)
SELECT LEVEL,
       MOD(LEVEL - 1, 10) + 1,
       MOD(LEVEL - 1, 5) + 1,
       MOD(LEVEL, 4) + 1,
       (MOD(LEVEL, 4) + 1) * CASE MOD(LEVEL - 1, 5) + 1 WHEN 1 THEN 25000 WHEN 2 THEN 18000 WHEN 3 THEN 12000 WHEN 4 THEN 30000 ELSE 9000 END,
       CASE MOD(LEVEL, 3) WHEN 0 THEN 'SHIPPED' WHEN 1 THEN 'NEW' ELSE 'PAID' END,
       DATE '2026-01-01' + LEVEL
FROM dual CONNECT BY LEVEL <= 50;

COMMIT;
SELECT 'customers' tbl, COUNT(*) cnt FROM demo.customers
UNION ALL SELECT 'products', COUNT(*) FROM demo.products
UNION ALL SELECT 'orders', COUNT(*) FROM demo.orders;
EXIT
