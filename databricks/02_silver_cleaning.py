# Databricks notebook source
# MAGIC %md
# MAGIC # 02 — Silver Layer: Cleaning & Conformance
# MAGIC **Retail BI Medallion Pipeline** — Bronze → Silver (clean, typed, validated)
# MAGIC
# MAGIC Transforms raw Bronze tables into clean Silver tables:
# MAGIC - Proper data types (dates, timestamps, numerics)
# MAGIC - Trimmed strings, deduplication on primary keys
# MAGIC - Referential-integrity flags (e.g. sales lines whose product_id is missing
# MAGIC   from the product catalog are kept but flagged `is_unmapped_product`)
# MAGIC - Basic quality rules (non-negative quantities, valid date ranges)

# COMMAND ----------

from pyspark.sql import functions as F

B = "workspace.retail_bronze"
S = "workspace.retail_silver"

def save(df, name):
    df.write.mode("overwrite").format("delta").saveAsTable(f"{S}.{name}")
    print(f"silver.{name:<18} {df.count():>8,} rows")

# COMMAND ----------

# DBTITLE 1,Dimensions
campaigns = (
    spark.table(f"{B}.dim_campaigns")
    .select(
        F.trim("campaign_id").alias("campaign_id"),
        F.trim("campaign_name").alias("campaign_name"),
        F.trim("channel").alias("channel"),
        F.trim("objective").alias("objective"),
        F.col("budget").cast("decimal(12,2)").alias("budget"),
        F.to_date("start_date").alias("start_date"),
        F.to_date("end_date").alias("end_date"),
        F.trim("status").alias("status"),
    )
    .dropDuplicates(["campaign_id"])
)
save(campaigns, "dim_campaigns")

categories = (
    spark.table(f"{B}.dim_categories")
    .select(F.trim("category_id").alias("category_id"),
            F.trim("category_name").alias("category_name"),
            F.trim("description").alias("description"))
    .dropDuplicates(["category_id"])
)
save(categories, "dim_categories")

customers = (
    spark.table(f"{B}.dim_customers")
    .select(
        F.trim("customer_id").alias("customer_id"),
        F.trim("first_name").alias("first_name"),
        F.trim("last_name").alias("last_name"),
        F.trim("gender").alias("gender"),
        F.col("age").cast("int").alias("age"),
        F.lower(F.trim("email")).alias("email"),
        F.trim("phone").alias("phone"),
        F.trim("city").alias("city"),
        F.to_date("join_date").alias("join_date"),
        F.trim("segment").alias("segment"),
        F.trim("status").alias("status"),
        F.col("loyalty_points").cast("int").alias("loyalty_points"),
    )
    .filter(F.col("age").isNull() | F.col("age").between(0, 120))
    .dropDuplicates(["customer_id"])
)
save(customers, "dim_customers")

products = (
    spark.table(f"{B}.dim_products")
    .select(
        F.trim("product_id").alias("product_id"),
        F.trim("product_name").alias("product_name"),
        F.trim("brand").alias("brand"),
        F.trim("category_id").alias("category_id"),
        F.trim("supplier_id").alias("supplier_id"),
        F.col("unit_cost").cast("decimal(10,2)").alias("unit_cost"),
        F.col("unit_price").cast("decimal(10,2)").alias("unit_price"),
        F.col("reorder_level").cast("int").alias("reorder_level"),
        F.col("popularity_weight").cast("int").alias("popularity_weight"),
        F.trim("status").alias("status"),
    )
    .dropDuplicates(["product_id"])
)
save(products, "dim_products")

suppliers = (
    spark.table(f"{B}.dim_suppliers")
    .select(
        F.trim("supplier_id").alias("supplier_id"),
        F.trim("supplier_name").alias("supplier_name"),
        F.trim("country").alias("country"),
        F.trim("contact_name").alias("contact_name"),
        F.lower(F.trim("email")).alias("email"),
        F.trim("phone").alias("phone"),
        F.trim("supplier_type").alias("supplier_type"),
        F.trim("status").alias("status"),
    )
    .dropDuplicates(["supplier_id"])
)
save(suppliers, "dim_suppliers")

# COMMAND ----------

# DBTITLE 1,Facts
sales = (
    spark.table(f"{B}.fact_sales")
    .select(
        F.trim("sale_id").alias("sale_id"),
        F.trim("customer_id").alias("customer_id"),
        F.to_timestamp("sale_datetime").alias("sale_datetime"),
        F.trim("payment_method").alias("payment_method"),
        F.trim("sales_channel").alias("sales_channel"),
        F.coalesce(F.col("discount_percent").cast("decimal(5,2)"), F.lit(0)).alias("discount_percent"),
    )
    .filter(F.col("sale_datetime").isNotNull())
    .dropDuplicates(["sale_id"])
)
# FK flag: customer exists?
sales = sales.join(customers.select("customer_id").withColumn("_cust_ok", F.lit(True)),
                   "customer_id", "left") \
             .withColumn("is_unknown_customer", F.col("_cust_ok").isNull()).drop("_cust_ok")
save(sales, "fact_sales")

items = (
    spark.table(f"{B}.fact_sales_items")
    .select(
        F.trim("sale_item_id").alias("sale_item_id"),
        F.trim("sale_id").alias("sale_id"),
        F.trim("product_id").alias("product_id"),
        F.col("quantity").cast("int").alias("quantity"),
        F.col("unit_price").cast("decimal(10,2)").alias("unit_price"),
        F.col("unit_cost").cast("decimal(10,2)").alias("unit_cost"),
    )
    .filter((F.col("quantity") > 0) & (F.col("unit_price") >= 0))
    .dropDuplicates(["sale_item_id"])
)
# KEY QUALITY FINDING: many sold product_ids are not in the product catalog.
items = items.join(products.select("product_id").withColumn("_prod_ok", F.lit(True)),
                   "product_id", "left") \
             .withColumn("is_unmapped_product", F.col("_prod_ok").isNull()).drop("_prod_ok")
save(items, "fact_sales_items")

payments = (
    spark.table(f"{B}.fact_payments")
    .select(
        F.trim("payment_id").alias("payment_id"),
        F.trim("sale_id").alias("sale_id"),
        F.trim("payment_method").alias("payment_method"),
        F.trim("payment_status").alias("payment_status"),
        F.col("transaction_fee").cast("decimal(10,2)").alias("transaction_fee"),
    )
    .dropDuplicates(["payment_id"])
)
save(payments, "fact_payments")

returns = (
    spark.table(f"{B}.fact_returns")
    .select(
        F.trim("return_id").alias("return_id"),
        F.trim("sale_item_id").alias("sale_item_id"),
        F.to_date("return_date").alias("return_date"),
        F.col("quantity_returned").cast("int").alias("quantity_returned"),
        F.trim("return_reason").alias("return_reason"),
    )
    .filter(F.col("quantity_returned") > 0)
    .dropDuplicates(["return_id"])
)
save(returns, "fact_returns")

leads = (
    spark.table(f"{B}.fact_leads")
    .select(
        F.trim("lead_id").alias("lead_id"),
        F.trim("campaign_id").alias("campaign_id"),
        F.to_date("lead_date").alias("lead_date"),
        F.trim("lead_source").alias("lead_source"),
        F.trim("status").alias("status"),
        F.nullif(F.trim("customer_id"), F.lit("")).alias("customer_id"),
        F.to_date("conversion_date").alias("conversion_date"),
    )
    .dropDuplicates(["lead_id"])
)
save(leads, "fact_leads")

inventory = (
    spark.table(f"{B}.fact_inventory")
    .select(
        F.trim("inventory_id").alias("inventory_id"),
        F.trim("product_id").alias("product_id"),
        F.trim("warehouse").alias("warehouse"),
        F.to_date("snapshot_date").alias("snapshot_date"),
        F.col("stock_on_hand").cast("int").alias("stock_on_hand"),
        F.col("reserved_stock").cast("int").alias("reserved_stock"),
        F.col("available_stock").cast("int").alias("available_stock"),
        F.col("reorder_level").cast("int").alias("reorder_level"),
    )
    .dropDuplicates(["inventory_id"])
)
save(inventory, "fact_inventory")

# COMMAND ----------

# DBTITLE 1,Data-quality report
# MAGIC %sql
# MAGIC SELECT 'unmapped product lines' AS quality_check,
# MAGIC        SUM(CASE WHEN is_unmapped_product THEN 1 ELSE 0 END) AS failing_rows,
# MAGIC        ROUND(100 * AVG(CASE WHEN is_unmapped_product THEN 1.0 ELSE 0 END), 2) AS pct
# MAGIC FROM workspace.retail_silver.fact_sales_items
# MAGIC UNION ALL
# MAGIC SELECT 'unknown customer on sale',
# MAGIC        SUM(CASE WHEN is_unknown_customer THEN 1 ELSE 0 END),
# MAGIC        ROUND(100 * AVG(CASE WHEN is_unknown_customer THEN 1.0 ELSE 0 END), 2)
# MAGIC FROM workspace.retail_silver.fact_sales
