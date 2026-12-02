-- Run as SYS against the pluggable database FREEPDB1.
-- Creates the replication user used by the Fabric connection and the demo schema owner.
WHENEVER SQLERROR EXIT FAILURE
SET ECHO ON

CREATE USER fabric_mirror IDENTIFIED BY "FabricMirror#2026";
GRANT CREATE SESSION TO fabric_mirror;
GRANT SELECT_CATALOG_ROLE TO fabric_mirror;
GRANT CONNECT, RESOURCE TO fabric_mirror;
GRANT EXECUTE_CATALOG_ROLE TO fabric_mirror;
GRANT FLASHBACK ANY TABLE TO fabric_mirror;
GRANT SELECT ANY DICTIONARY TO fabric_mirror;
GRANT SELECT ANY TABLE TO fabric_mirror;
GRANT LOGMINING TO fabric_mirror;

CREATE USER demo IDENTIFIED BY "Demo#2026" QUOTA UNLIMITED ON USERS;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO demo;

CREATE TABLE demo.customers (
  customer_id   NUMBER        PRIMARY KEY,
  customer_name VARCHAR2(100) NOT NULL,
  segment       VARCHAR2(30),
  country       VARCHAR2(40),
  created_at    TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE TABLE demo.products (
  product_id   NUMBER        PRIMARY KEY,
  product_name VARCHAR2(100) NOT NULL,
  category     VARCHAR2(40),
  list_price   NUMBER(10,2)
);

CREATE TABLE demo.orders (
  order_id    NUMBER        PRIMARY KEY,
  customer_id NUMBER        NOT NULL REFERENCES demo.customers(customer_id),
  product_id  NUMBER        NOT NULL REFERENCES demo.products(product_id),
  quantity    NUMBER(6)     NOT NULL,
  amount      NUMBER(12,2)  NOT NULL,
  status      VARCHAR2(20)  DEFAULT 'NEW',
  order_date  DATE          DEFAULT SYSDATE
);

-- Required for mirroring: table-level supplemental logging.
ALTER TABLE demo.customers ADD SUPPLEMENTAL LOG DATA (ALL) COLUMNS;
ALTER TABLE demo.products  ADD SUPPLEMENTAL LOG DATA (ALL) COLUMNS;
ALTER TABLE demo.orders    ADD SUPPLEMENTAL LOG DATA (ALL) COLUMNS;
EXIT
