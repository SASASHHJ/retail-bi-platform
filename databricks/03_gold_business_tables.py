# Databricks notebook source
# MAGIC %md
# MAGIC # 03 — Gold Layer: Business-Ready Tables
# MAGIC **Retail BI Medallion Pipeline** — Silver → Gold (aggregated, analytics-ready)
# MAGIC
# MAGIC Builds the business tables that feed reporting:
# MAGIC - `sales_enriched` — line-level revenue / cost / margin with discounts applied
# MAGIC - `monthly_revenue`, `revenue_by_city`, `revenue_by_channel`, `revenue_by_segment`
# MAGIC - `payment_summary`, `returns_summary`, `marketing_funnel`
# MAGIC - `kpi_summary` — the executive KPIs shown on the Power BI dashboard

# COMMAND ----------

from pyspark.sql import functions as F

S = "workspace.retail_silver"
G = "workspace.retail_gold"

def save(df, name):
    df.write.mode("overwrite").format("delta").saveAsTable(f"{G}.{name}")
    print(f"gold.{name:<20} {df.count():>8,} rows")

# COMMAND ----------

# DBTITLE 1,sales_enriched (line level, discount applied)
items  = spark.table(f"{S}.fact_sales_items")
sales  = spark.table(f"{S}.fact_sales")
cust   = spark.table(f"{S}.dim_customers")
prod   = spark.table(f"{S}.dim_products")
cat    = spark.table(f"{S}.dim_categories")

enriched = (
    items.join(sales, "sale_id", "inner")
    .join(cust.select("customer_id", "city", "segment"), "customer_id", "left")
    .join(prod.select("product_id", "product_name", "brand", "category_id"), "product_id", "left")
    .join(cat.select("category_id", "category_name"), "category_id", "left")
    .withColumn("gross_revenue", F.col("quantity") * F.col("unit_price"))
    .withColumn("net_revenue",
                F.col("quantity") * F.col("unit_price") * (1 - F.col("discount_percent") / 100))
    .withColumn("total_cost", F.col("quantity") * F.col("unit_cost"))
    .withColumn("gross_profit",
                F.col("quantity") * F.col("unit_price") * (1 - F.col("discount_percent") / 100)
                - F.col("quantity") * F.col("unit_cost"))
    .withColumn("sale_date", F.to_date("sale_datetime"))
)
save(enriched, "sales_enriched")

# COMMAND ----------

# DBTITLE 1,Revenue aggregates
save(
    enriched.groupBy(F.date_trunc("month", "sale_date").cast("date").alias("month"))
    .agg(F.round(F.sum("net_revenue"), 2).alias("net_revenue"),
         F.round(F.sum("gross_profit"), 2).alias("gross_profit"),
         F.countDistinct("sale_id").alias("orders"))
    .orderBy("month"),
    "monthly_revenue",
)

save(
    enriched.groupBy("city")
    .agg(F.round(F.sum("net_revenue"), 2).alias("net_revenue"),
         F.countDistinct("sale_id").alias("orders"))
    .orderBy(F.desc("net_revenue")),
    "revenue_by_city",
)

save(
    enriched.groupBy("sales_channel")
    .agg(F.round(F.sum("net_revenue"), 2).alias("net_revenue"),
         F.countDistinct("sale_id").alias("orders")),
    "revenue_by_channel",
)

seg = enriched.groupBy("segment").agg(F.round(F.sum("net_revenue"), 2).alias("net_revenue"))
total = seg.agg(F.sum("net_revenue").alias("_total"))
save(
    seg.crossJoin(total)
       .withColumn("revenue_share_pct", F.round(100 * F.col("net_revenue") / F.col("_total"), 2))
       .drop("_total"),
    "revenue_by_segment",
)

# COMMAND ----------

# DBTITLE 1,Payments / Returns / Marketing
pay = spark.table(f"{S}.fact_payments")
save(
    pay.groupBy("payment_status", "payment_method")
    .agg(F.count("*").alias("payments"),
         F.round(F.sum("transaction_fee"), 2).alias("total_fees"),
         F.round(F.avg("transaction_fee"), 2).alias("avg_fee")),
    "payment_summary",
)

ret = spark.table(f"{S}.fact_returns")
quality_reasons = ["Defective", "Damaged", "Poor Quality", "Expired"]
save(
    ret.groupBy("return_reason")
    .agg(F.count("*").alias("return_events"),
         F.sum("quantity_returned").alias("units_returned"))
    .withColumn("is_quality_issue", F.col("return_reason").isin(quality_reasons)),
    "returns_summary",
)

leads = spark.table(f"{S}.fact_leads")
camps = spark.table(f"{S}.dim_campaigns")
funnel = (
    leads.groupBy("campaign_id", "status")
    .agg(F.count("*").alias("leads"))
    .join(camps.select("campaign_id", "campaign_name", "channel", "budget"), "campaign_id", "left")
)
save(funnel, "marketing_funnel")

conv = (
    leads.join(camps.select("campaign_id", "channel", "budget"), "campaign_id", "left")
    .groupBy("channel")
    .agg(F.count("*").alias("total_leads"),
         F.sum(F.when(F.col("status") == "Converted", 1).otherwise(0)).alias("converted"),
         F.first("budget").alias("_b"))
    .withColumn("conversion_rate_pct", F.round(100 * F.col("converted") / F.col("total_leads"), 2))
    .drop("_b")
)
save(conv, "conversion_by_channel")

# COMMAND ----------

# DBTITLE 1,kpi_summary (executive KPIs — should match the Power BI dashboard)
kpis = (
    enriched.agg(
        F.round(F.sum("net_revenue"), 2).alias("net_revenue"),
        F.round(100 * F.sum("gross_profit") / F.sum("net_revenue"), 2).alias("gross_margin_pct"),
        F.countDistinct("sale_id").alias("orders"),
        F.round(F.sum("net_revenue") / F.countDistinct("sale_id"), 2).alias("avg_order_value"),
        F.round(100 * F.avg(F.col("is_unmapped_product").cast("double")), 2).alias("unmapped_product_pct"),
    )
    .withColumn("computed_at", F.current_timestamp())
)
save(kpis, "kpi_summary")
display(spark.table(f"{G}.kpi_summary"))

# COMMAND ----------

# DBTITLE 1,Final check - all gold tables
# MAGIC %sql
# MAGIC SHOW TABLES IN workspace.retail_gold
