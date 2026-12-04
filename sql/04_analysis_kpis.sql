-- ============================================================
-- Retail BI Project - KPI & Analysis Queries
-- Net revenue = line revenue x (1 - sale discount%)
-- ============================================================

-- ============ A. SALES PERFORMANCE ============

-- A1. Headline KPIs
SELECT
  COUNT(DISTINCT s.sale_id)                                   AS orders,
  SUM(i.quantity)                                             AS units_sold,
  ROUND(SUM(i.quantity*i.unit_price), 2)                      AS gross_revenue,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)), 2) AS net_revenue,
  ROUND(SUM(i.quantity*(i.unit_price-i.unit_cost)), 2)        AS gross_profit,
  ROUND(100*SUM(i.quantity*(i.unit_price-i.unit_cost))
        / SUM(i.quantity*i.unit_price), 2)                    AS gross_margin_pct,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0))
        / COUNT(DISTINCT s.sale_id), 2)                       AS avg_order_value
FROM fact_sales s JOIN fact_sales_items i USING (sale_id);

-- A2. Monthly net revenue trend
SELECT DATE_TRUNC('month', s.sale_datetime)::date AS month,
  COUNT(DISTINCT s.sale_id) AS orders,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue
FROM fact_sales s JOIN fact_sales_items i USING (sale_id)
GROUP BY 1 ORDER BY 1;

-- A3. Yearly revenue + growth
WITH yearly AS (
  SELECT EXTRACT(YEAR FROM s.sale_datetime)::int AS yr,
    SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)) AS rev
  FROM fact_sales s JOIN fact_sales_items i USING (sale_id) GROUP BY 1)
SELECT yr, ROUND(rev,2) AS net_revenue,
  ROUND(100*(rev - LAG(rev) OVER (ORDER BY yr))/LAG(rev) OVER (ORDER BY yr),2) AS yoy_pct
FROM yearly ORDER BY yr;

-- A4. Revenue by sales channel
SELECT s.sales_channel,
  COUNT(DISTINCT s.sale_id) AS orders,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0))/COUNT(DISTINCT s.sale_id),2) AS aov
FROM fact_sales s JOIN fact_sales_items i USING (sale_id)
GROUP BY 1 ORDER BY 3 DESC;

-- A5. Discount impact
SELECT s.discount_percent,
  COUNT(DISTINCT s.sale_id) AS orders,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue,
  ROUND(SUM(i.quantity*i.unit_price*s.discount_percent/100.0),2)     AS discount_given
FROM fact_sales s JOIN fact_sales_items i USING (sale_id)
GROUP BY 1 ORDER BY 1;

-- ============ B. CUSTOMER BEHAVIOR ============

-- B1. Customer base overview
SELECT segment, COUNT(*) AS customers,
  ROUND(AVG(age),1) AS avg_age, ROUND(AVG(loyalty_points)) AS avg_loyalty
FROM dim_customers GROUP BY 1 ORDER BY 2 DESC;

-- B2. Repeat purchase rate & revenue per customer
WITH per_cust AS (
  SELECT s.customer_id, COUNT(DISTINCT s.sale_id) AS orders,
    SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)) AS rev
  FROM fact_sales s JOIN fact_sales_items i USING (sale_id) GROUP BY 1)
SELECT COUNT(*) AS buying_customers,
  ROUND(100.0*COUNT(*) FILTER (WHERE orders>1)/COUNT(*),1) AS repeat_rate_pct,
  ROUND(AVG(orders),1) AS avg_orders_per_customer,
  ROUND(AVG(rev),2)    AS avg_revenue_per_customer
FROM per_cust;

-- B3. Top 10 customers by net revenue
SELECT s.customer_id, c.first_name||' '||c.last_name AS customer, c.segment, c.city,
  COUNT(DISTINCT s.sale_id) AS orders,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue
FROM fact_sales s JOIN fact_sales_items i USING (sale_id)
JOIN dim_customers c USING (customer_id)
GROUP BY 1,2,3,4 ORDER BY 6 DESC LIMIT 10;

-- B4. Revenue by customer segment
SELECT c.segment,
  COUNT(DISTINCT s.customer_id) AS customers,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0))
        /COUNT(DISTINCT s.customer_id),2) AS revenue_per_customer
FROM fact_sales s JOIN fact_sales_items i USING (sale_id)
JOIN dim_customers c USING (customer_id)
GROUP BY 1 ORDER BY 3 DESC;

-- B5. Top cities by revenue
SELECT c.city, COUNT(DISTINCT s.customer_id) AS customers,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue
FROM fact_sales s JOIN fact_sales_items i USING (sale_id)
JOIN dim_customers c USING (customer_id)
GROUP BY 1 ORDER BY 3 DESC LIMIT 10;

-- ============ C. PRODUCT PERFORMANCE ============

-- C1. Top 10 mapped products by revenue
SELECT p.product_id, p.product_name, p.brand, cat.category_name,
  SUM(i.quantity) AS units,
  ROUND(SUM(i.quantity*i.unit_price),2) AS gross_revenue,
  ROUND(100*SUM(i.quantity*(i.unit_price-i.unit_cost))/SUM(i.quantity*i.unit_price),1) AS margin_pct
FROM fact_sales_items i JOIN dim_products p USING (product_id)
LEFT JOIN dim_categories cat USING (category_id)
WHERE p.status <> 'Unmapped'
GROUP BY 1,2,3,4 ORDER BY 6 DESC LIMIT 10;

-- C2. Revenue by category (mapped products only)
SELECT COALESCE(cat.category_name,'(Unmapped)') AS category,
  SUM(i.quantity) AS units,
  ROUND(SUM(i.quantity*i.unit_price),2) AS gross_revenue,
  ROUND(100*SUM(i.quantity*(i.unit_price-i.unit_cost))/SUM(i.quantity*i.unit_price),1) AS margin_pct
FROM fact_sales_items i JOIN dim_products p USING (product_id)
LEFT JOIN dim_categories cat USING (category_id)
GROUP BY 1 ORDER BY 3 DESC;

-- C3. Unmapped product exposure
SELECT p.status, COUNT(DISTINCT p.product_id) AS products,
  ROUND(SUM(i.quantity*i.unit_price),2) AS gross_revenue,
  ROUND(100.0*SUM(i.quantity*i.unit_price)
    /(SELECT SUM(quantity*unit_price) FROM fact_sales_items),1) AS pct_of_revenue
FROM fact_sales_items i JOIN dim_products p USING (product_id)
GROUP BY 1;

-- ============ D. INVENTORY ============

-- D1. Stock health (latest snapshot)
SELECT
  COUNT(*) AS skus_tracked,
  COUNT(*) FILTER (WHERE available_stock <= reorder_level) AS at_or_below_reorder,
  COUNT(*) FILTER (WHERE available_stock = 0) AS stocked_out
FROM fact_inventory;

-- D2. Products needing reorder, with sales velocity
WITH velocity AS (
  SELECT i.product_id, SUM(i.quantity)/819.0 AS units_per_day  -- 819 days in range
  FROM fact_sales_items i GROUP BY 1)
SELECT inv.product_id, p.product_name, inv.warehouse,
  inv.available_stock, inv.reorder_level,
  ROUND(v.units_per_day,1) AS units_per_day,
  ROUND(inv.available_stock/NULLIF(v.units_per_day,0),1) AS days_of_cover
FROM fact_inventory inv
JOIN dim_products p USING (product_id)
LEFT JOIN velocity v USING (product_id)
WHERE inv.available_stock <= inv.reorder_level
ORDER BY days_of_cover NULLS FIRST LIMIT 15;

-- D3. Stock by warehouse
SELECT warehouse, COUNT(*) AS skus, SUM(stock_on_hand) AS on_hand,
  SUM(reserved_stock) AS reserved, SUM(available_stock) AS available
FROM fact_inventory GROUP BY 1 ORDER BY 3 DESC;

-- ============ E. SUPPLIER PERFORMANCE ============

-- E1. Revenue & margin by supplier (top 10, mapped only)
SELECT sup.supplier_id, sup.supplier_name, sup.country,
  COUNT(DISTINCT p.product_id) AS products,
  ROUND(SUM(i.quantity*i.unit_price),2) AS gross_revenue,
  ROUND(100*SUM(i.quantity*(i.unit_price-i.unit_cost))/SUM(i.quantity*i.unit_price),1) AS margin_pct
FROM fact_sales_items i
JOIN dim_products p USING (product_id)
JOIN dim_suppliers sup USING (supplier_id)
GROUP BY 1,2,3 ORDER BY 5 DESC LIMIT 10;

-- E2. Supplier return rates (quality proxy)
SELECT sup.supplier_name,
  SUM(i.quantity) AS units_sold,
  COALESCE(SUM(r.quantity_returned),0) AS units_returned,
  ROUND(100.0*COALESCE(SUM(r.quantity_returned),0)/SUM(i.quantity),2) AS return_rate_pct
FROM fact_sales_items i
JOIN dim_products p USING (product_id)
JOIN dim_suppliers sup USING (supplier_id)
LEFT JOIN fact_returns r USING (sale_item_id)
GROUP BY 1 HAVING SUM(i.quantity) > 5000 ORDER BY 4 DESC LIMIT 10;

-- ============ F. PAYMENTS ============

-- F1. Payment status funnel
SELECT payment_status, COUNT(*) AS payments,
  ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct,
  ROUND(SUM(transaction_fee),2) AS fees
FROM fact_payments GROUP BY 1 ORDER BY 2 DESC;

-- F2. Failure/refund rate by method
SELECT payment_method, COUNT(*) AS payments,
  ROUND(100.0*COUNT(*) FILTER (WHERE payment_status='Failed')/COUNT(*),2)   AS failed_pct,
  ROUND(100.0*COUNT(*) FILTER (WHERE payment_status='Refunded')/COUNT(*),2) AS refunded_pct,
  ROUND(AVG(transaction_fee),2) AS avg_fee
FROM fact_payments GROUP BY 1 ORDER BY 2 DESC;

-- F3. Revenue at risk from non-completed payments
SELECT pay.payment_status,
  ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS net_revenue
FROM fact_payments pay
JOIN fact_sales s USING (sale_id)
JOIN fact_sales_items i USING (sale_id)
WHERE pay.payment_status <> 'Completed'
GROUP BY 1;

-- ============ G. RETURNS ============

-- G1. Overall return rate
SELECT
  (SELECT SUM(quantity) FROM fact_sales_items) AS units_sold,
  SUM(r.quantity_returned) AS units_returned,
  ROUND(100.0*SUM(r.quantity_returned)/(SELECT SUM(quantity) FROM fact_sales_items),2) AS unit_return_rate_pct,
  ROUND(SUM(r.quantity_returned*i.unit_price),2) AS returned_value
FROM fact_returns r JOIN fact_sales_items i USING (sale_item_id);

-- G2. Returns by reason
SELECT return_reason, COUNT(*) AS returns, SUM(quantity_returned) AS units,
  ROUND(100.0*SUM(quantity_returned)/SUM(SUM(quantity_returned)) OVER (),1) AS pct_units
FROM fact_returns GROUP BY 1 ORDER BY 3 DESC;

-- G3. Return rate by category
SELECT COALESCE(cat.category_name,'(Unmapped)') AS category,
  SUM(i.quantity) AS units_sold, COALESCE(SUM(r.quantity_returned),0) AS units_returned,
  ROUND(100.0*COALESCE(SUM(r.quantity_returned),0)/SUM(i.quantity),2) AS return_rate_pct
FROM fact_sales_items i
JOIN dim_products p USING (product_id)
LEFT JOIN dim_categories cat USING (category_id)
LEFT JOIN fact_returns r USING (sale_item_id)
GROUP BY 1 ORDER BY 4 DESC;

-- ============ H. MARKETING CAMPAIGNS ============

-- H1. Campaign funnel & efficiency
SELECT c.campaign_id, c.campaign_name, c.channel, c.budget,
  COUNT(l.lead_id) AS leads,
  COUNT(*) FILTER (WHERE l.status='Converted') AS conversions,
  ROUND(100.0*COUNT(*) FILTER (WHERE l.status='Converted')/COUNT(l.lead_id),1) AS conv_rate_pct,
  ROUND(c.budget/NULLIF(COUNT(l.lead_id),0),2) AS cost_per_lead,
  ROUND(c.budget/NULLIF(COUNT(*) FILTER (WHERE l.status='Converted'),0),2) AS cost_per_conversion
FROM dim_campaigns c LEFT JOIN fact_leads l USING (campaign_id)
GROUP BY 1,2,3,4 ORDER BY 7 DESC;

-- H2. Channel effectiveness (aggregated)
SELECT c.channel, SUM(DISTINCT c.budget) AS budget, COUNT(l.lead_id) AS leads,
  COUNT(*) FILTER (WHERE l.status='Converted') AS conversions,
  ROUND(100.0*COUNT(*) FILTER (WHERE l.status='Converted')/COUNT(l.lead_id),1) AS conv_rate_pct
FROM dim_campaigns c LEFT JOIN fact_leads l USING (campaign_id)
GROUP BY 1 ORDER BY 5 DESC;

-- H3. Revenue generated by converted campaign customers (post-conversion)
SELECT ROUND(SUM(i.quantity*i.unit_price*(1-s.discount_percent/100.0)),2) AS attributed_revenue,
  COUNT(DISTINCT l.customer_id) AS converted_customers
FROM fact_leads l
JOIN fact_sales s ON s.customer_id = l.customer_id
  AND s.sale_datetime::date >= l.conversion_date
JOIN fact_sales_items i USING (sale_id)
WHERE l.status='Converted';
