-- ============================================================
-- Retail BI Project - Data Import
-- Run with: psql -d retail_bi -f 02_import_data.sql
-- Assumes CSV files are in ./data/ relative to psql launch dir
-- ============================================================

-- Dimensions first (FK targets)
\copy dim_categories FROM 'data/dim_categories.csv' CSV HEADER;
\copy dim_suppliers  FROM 'data/dim_suppliers.csv'  CSV HEADER;
\copy dim_customers  FROM 'data/dim_customers.csv'  CSV HEADER;
\copy dim_campaigns  FROM 'data/dim_campaigns.csv'  CSV HEADER;
\copy dim_products   FROM 'data/dim_products.csv'   CSV HEADER;

-- Header facts
\copy fact_sales    FROM 'data/fact_sales.csv'    CSV HEADER;
\copy fact_payments FROM 'data/fact_payments.csv' CSV HEADER;

-- DATA QUALITY FIX: fact_sales_items references 281 distinct products,
-- but dim_products only contains 87 (P00001-P00087). We stage the file,
-- create placeholder rows for unmapped products so referential integrity
-- holds, then load the fact table. Documented as a finding in the report.
CREATE TABLE staging_sales_items (LIKE fact_sales_items);
\copy staging_sales_items FROM 'data/fact_sales_items.csv' CSV HEADER;

INSERT INTO dim_products (product_id, product_name, status)
SELECT DISTINCT s.product_id, 'Unmapped Product ' || s.product_id, 'Unmapped'
FROM staging_sales_items s
WHERE NOT EXISTS (SELECT 1 FROM dim_products p WHERE p.product_id = s.product_id);

INSERT INTO fact_sales_items SELECT * FROM staging_sales_items;
DROP TABLE staging_sales_items;

-- Remaining facts (depend on sales_items / products)
\copy fact_returns   FROM 'data/fact_returns.csv'   CSV HEADER;
\copy fact_inventory FROM 'data/fact_inventory.csv' CSV HEADER;
\copy fact_leads     FROM 'data/fact_leads.csv'     CSV HEADER;

ANALYZE;
