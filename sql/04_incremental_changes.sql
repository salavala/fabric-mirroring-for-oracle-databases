-- Incremental load: inserts, updates and deletes. Run as DEMO against FREEPDB1 AFTER the mirror shows the initial rows.
-- Re-runnable: new keys are derived from current max values (the delete only applies the first time).
WHENEVER SQLERROR EXIT FAILURE

INSERT INTO demo.customers (customer_id, customer_name, segment, country)
SELECT NVL(MAX(customer_id), 0) + 1, 'Incremental Bank ' || TO_CHAR(SYSDATE, 'HH24MISS'), 'Enterprise', 'United States' FROM demo.customers;
INSERT INTO demo.customers (customer_id, customer_name, segment, country)
SELECT NVL(MAX(customer_id), 0) + 1, 'Incremental Credit ' || TO_CHAR(SYSDATE, 'HH24MISS'), 'SMB', 'Canada' FROM demo.customers;

INSERT INTO demo.orders (order_id, customer_id, product_id, quantity, amount, status)
SELECT (SELECT NVL(MAX(order_id), 0) FROM demo.orders) + LEVEL,
       (SELECT MAX(customer_id) FROM demo.customers),
       MOD(LEVEL, 5) + 1,
       LEVEL,
       LEVEL * 10000,
       'NEW'
FROM dual CONNECT BY LEVEL <= 5;

UPDATE demo.orders SET status = 'SHIPPED' WHERE status = 'NEW' AND order_id <= 20;
UPDATE demo.customers SET segment = 'Enterprise' WHERE customer_id = 4;

DELETE FROM demo.orders WHERE order_id = 1;

COMMIT;
SELECT 'customers' tbl, COUNT(*) cnt FROM demo.customers
UNION ALL SELECT 'orders', COUNT(*) FROM demo.orders;
EXIT
