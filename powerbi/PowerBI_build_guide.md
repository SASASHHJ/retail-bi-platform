# Power BI Dashboard - Build Guide

## 1. Connect to the data
**Option A - PostgreSQL (recommended for the internship):**
Get Data > PostgreSQL database > server `localhost`, database `retail_bi` > Import mode > select all 11 tables.

**Option B - CSV:** Get Data > Text/CSV > load the 11 files from the `data/` folder.

## 2. Create a Date table
Modeling > New table:
```
Date = CALENDAR(DATE(2023,1,1), DATE(2025,3,31))
```
Add columns: `Year = YEAR('Date'[Date])`, `Month = FORMAT('Date'[Date],"YYYY-MM")`, `MonthName = FORMAT('Date'[Date],"MMM")`.
Mark it as a date table (Table tools > Mark as date table).

## 3. Model relationships (star schema)
Set these single-direction (1:*) relationships in Model view:

| From (1) | To (*) | Column |
|---|---|---|
| dim_customers | fact_sales | customer_id |
| fact_sales | fact_sales_items | sale_id |
| dim_products | fact_sales_items | product_id |
| dim_categories | dim_products | category_id |
| dim_suppliers | dim_products | supplier_id |
| fact_sales | fact_payments | sale_id |
| fact_sales_items | fact_returns | sale_item_id |
| dim_products | fact_inventory | product_id |
| dim_campaigns | fact_leads | campaign_id |
| Date | fact_sales | Date -> sale_datetime (create `sale_date = fact_sales[sale_datetime].[Date]` first) |
| Date | fact_returns | Date -> return_date (inactive, activate with USERELATIONSHIP when needed) |

Note: dim_categories/dim_suppliers -> dim_products -> fact_sales_items forms a snowflake; that is fine.

## 4. Add measures
Paste everything from `DAX_measures.txt` into a dedicated Measures table.

## 5. Report pages

### Page 1 - Executive Overview
- KPI cards: Net Revenue, Gross Margin %, Orders, Avg Order Value, Return Rate %, Payment Success %
- Line chart: Net Revenue by Month (Date[Month])
- Bar chart: Net Revenue by sales_channel
- Donut: Net Revenue by customer segment
- Slicers: Year, sales_channel

### Page 2 - Sales & Products
- Bar: Top 10 products by Gross Revenue (filter out status = "Unmapped")
- Bar: Revenue and Gross Margin % by category_name
- Matrix: brand x category with Revenue, Margin %
- Card: % revenue from unmapped products (data quality callout)

### Page 3 - Customers
- Bar: Revenue by segment + Revenue per Customer
- Table: Top 10 customers (name, segment, city, orders, Net Revenue)
- Map/bar: Revenue by city
- Cards: Buying Customers, Repeat Rate %

### Page 4 - Inventory & Suppliers
- Table: SKUs where available_stock <= reorder_level (conditional formatting red)
- Bar: Available Stock by warehouse
- Bar: Revenue by supplier (top 10) with Margin % tooltip
- Bar: Return rate % by supplier (quality proxy)

### Page 5 - Payments & Returns
- Donut: payments by payment_status
- Bar: failed/refunded % by payment_method
- Card: Revenue At Risk
- Bar: Units Returned by return_reason
- Bar: Return Rate % by category

### Page 6 - Marketing
- Funnel: lead status (New > Contacted > Qualified > Converted / Lost)
- Bar: Conversion Rate % by campaign (sorted)
- Scatter: Cost per Conversion vs Conversion Rate % by campaign, size = budget
- Bar: Conversion Rate % by channel

## 6. Polish
- Consistent theme (View > Themes), currency format on revenue measures, % format on rates.
- Add a "Data quality" note on Page 2: 194 of 281 products sold are missing from dim_products (68.5% of revenue) and were loaded as placeholder "Unmapped" rows.
