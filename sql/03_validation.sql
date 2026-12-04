-- ============================================================
-- Retail BI Project - Data Validation
-- ============================================================

-- Row counts per table
SELECT 'dim_categories' t, COUNT(*) FROM dim_categories
UNION ALL SELECT 'dim_suppliers', COUNT(*) FROM dim_suppliers
UNION ALL SELECT 'dim_customers', COUNT(*) FROM dim_customers
UNION ALL SELECT 'dim_campaigns', COUNT(*) FROM dim_campaigns
UNION ALL SELECT 'dim_products', COUNT(*) FROM dim_products
UNION ALL SELECT 'fact_sales', COUNT(*) FROM fact_sales
UNION ALL SELECT 'fact_sales_items', COUNT(*) FROM fact_sales_items
UNION ALL SELECT 'fact_payments', COUNT(*) FROM fact_payments
UNION ALL SELECT 'fact_returns', COUNT(*) FROM fact_returns
UNION ALL SELECT 'fact_inventory', COUNT(*) FROM fact_inventory
UNION ALL SELECT 'fact_leads', COUNT(*) FROM fact_leads
ORDER BY 1;

-- Referential integrity spot checks (should all return 0)
SELECT COUNT(*) AS orphan_sales_customers
FROM fact_sales s LEFT JOIN dim_customers c USING (customer_id)
WHERE c.customer_id IS NULL;

SELECT COUNT(*) AS orphan_items_products
FROM fact_sales_items i LEFT JOIN dim_products p USING (product_id)
WHERE p.product_id IS NULL;

SELECT COUNT(*) AS orphan_returns
FROM fact_returns r LEFT JOIN fact_sales_items i USING (sale_item_id)
WHERE i.sale_item_id IS NULL;

-- Sanity: no return exceeds quantity sold
SELECT COUNT(*) AS overreturned
FROM fact_returns r JOIN fact_sales_items i USING (sale_item_id)
WHERE r.quantity_returned > i.quantity;

-- Payments match sales 1:1
SELECT (SELECT COUNT(*) FROM fact_sales) = (SELECT COUNT(*) FROM fact_payments) AS payments_match_sales;

-- Unmapped product share (data quality finding)
SELECT ROUND(100.0 * SUM(CASE WHEN p.status='Unmapped' THEN 1 ELSE 0 END) / COUNT(*), 1)
  AS pct_line_items_unmapped_product
FROM fact_sales_items i JOIN dim_products p USING (product_id);
