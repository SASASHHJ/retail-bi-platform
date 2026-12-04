-- ============================================================
-- Retail BI Project - Schema Creation
-- PostgreSQL DDL with primary and foreign keys
-- ============================================================

DROP TABLE IF EXISTS fact_returns, fact_payments, fact_sales_items, fact_sales,
  fact_inventory, fact_leads, dim_products, dim_categories, dim_suppliers,
  dim_customers, dim_campaigns, staging_sales_items CASCADE;

-- ---------- Dimensions ----------
CREATE TABLE dim_categories (
    category_id   VARCHAR(10) PRIMARY KEY,
    category_name VARCHAR(50) NOT NULL,
    description   TEXT
);

CREATE TABLE dim_suppliers (
    supplier_id   VARCHAR(10) PRIMARY KEY,
    supplier_name VARCHAR(100) NOT NULL,
    country       VARCHAR(50),
    contact_name  VARCHAR(100),
    email         VARCHAR(100),
    phone         VARCHAR(50),
    supplier_type VARCHAR(30),
    status        VARCHAR(20)
);

CREATE TABLE dim_products (
    product_id        VARCHAR(10) PRIMARY KEY,
    product_name      VARCHAR(100) NOT NULL,
    brand             VARCHAR(50),
    category_id       VARCHAR(10) REFERENCES dim_categories(category_id),
    supplier_id       VARCHAR(10) REFERENCES dim_suppliers(supplier_id),
    unit_cost         NUMERIC(10,2),
    unit_price        NUMERIC(10,2),
    reorder_level     INT,
    popularity_weight INT,
    status            VARCHAR(20)
);

CREATE TABLE dim_customers (
    customer_id    VARCHAR(10) PRIMARY KEY,
    first_name     VARCHAR(50),
    last_name      VARCHAR(50),
    gender         VARCHAR(10),
    age            INT CHECK (age BETWEEN 0 AND 120),
    email          VARCHAR(100),
    phone          VARCHAR(50),
    city           VARCHAR(50),
    join_date      DATE,
    segment        VARCHAR(20),
    status         VARCHAR(20),
    loyalty_points INT
);

CREATE TABLE dim_campaigns (
    campaign_id   VARCHAR(10) PRIMARY KEY,
    campaign_name VARCHAR(100),
    channel       VARCHAR(30),
    objective     VARCHAR(50),
    budget        NUMERIC(12,2),
    start_date    DATE,
    end_date      DATE,
    status        VARCHAR(20),
    CHECK (end_date >= start_date)
);

-- ---------- Facts ----------
CREATE TABLE fact_sales (
    sale_id          VARCHAR(10) PRIMARY KEY,
    customer_id      VARCHAR(10) NOT NULL REFERENCES dim_customers(customer_id),
    sale_datetime    TIMESTAMP NOT NULL,
    payment_method   VARCHAR(30),
    sales_channel    VARCHAR(30),
    discount_percent INT CHECK (discount_percent BETWEEN 0 AND 100)
);

CREATE TABLE fact_sales_items (
    sale_item_id VARCHAR(12) PRIMARY KEY,
    sale_id      VARCHAR(10) NOT NULL REFERENCES fact_sales(sale_id),
    product_id   VARCHAR(10) NOT NULL REFERENCES dim_products(product_id),
    quantity     INT CHECK (quantity > 0),
    unit_price   NUMERIC(10,2),
    unit_cost    NUMERIC(10,2)
);

CREATE TABLE fact_payments (
    payment_id      VARCHAR(12) PRIMARY KEY,
    sale_id         VARCHAR(10) NOT NULL REFERENCES fact_sales(sale_id),
    payment_method  VARCHAR(30),
    payment_status  VARCHAR(20),
    transaction_fee NUMERIC(8,2)
);

CREATE TABLE fact_returns (
    return_id         VARCHAR(12) PRIMARY KEY,
    sale_item_id      VARCHAR(12) NOT NULL REFERENCES fact_sales_items(sale_item_id),
    return_date       DATE,
    quantity_returned INT CHECK (quantity_returned > 0),
    return_reason     VARCHAR(50)
);

CREATE TABLE fact_inventory (
    inventory_id    VARCHAR(12) PRIMARY KEY,
    product_id      VARCHAR(10) NOT NULL REFERENCES dim_products(product_id),
    warehouse       VARCHAR(50),
    snapshot_date   DATE,
    stock_on_hand   INT,
    reserved_stock  INT,
    available_stock INT,
    reorder_level   INT
);

CREATE TABLE fact_leads (
    lead_id         VARCHAR(12) PRIMARY KEY,
    campaign_id     VARCHAR(10) NOT NULL REFERENCES dim_campaigns(campaign_id),
    lead_date       DATE,
    lead_source     VARCHAR(30),
    status          VARCHAR(20),
    customer_id     VARCHAR(10) REFERENCES dim_customers(customer_id),
    conversion_date DATE
);

-- Indexes on FK columns for query performance
CREATE INDEX idx_sales_customer   ON fact_sales(customer_id);
CREATE INDEX idx_sales_datetime   ON fact_sales(sale_datetime);
CREATE INDEX idx_items_sale       ON fact_sales_items(sale_id);
CREATE INDEX idx_items_product    ON fact_sales_items(product_id);
CREATE INDEX idx_payments_sale    ON fact_payments(sale_id);
CREATE INDEX idx_returns_item     ON fact_returns(sale_item_id);
CREATE INDEX idx_leads_campaign   ON fact_leads(campaign_id);
