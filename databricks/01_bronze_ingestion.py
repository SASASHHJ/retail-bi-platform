# Databricks notebook source
# MAGIC %md
# MAGIC # 01 — Bronze Layer: Raw Data Ingestion
# MAGIC **Retail BI Medallion Pipeline** — CSV Files → Bronze (raw, as-is)
# MAGIC
# MAGIC Reads the 11 raw CSV files from the Unity Catalog Volume and lands them as
# MAGIC Delta tables in `workspace.retail_bronze`. No transformation is applied —
# MAGIC Bronze keeps the data exactly as it arrived (all columns as STRING), plus
# MAGIC ingestion metadata for lineage.

# COMMAND ----------

# DBTITLE 1,Create schemas + raw volume
spark.sql("CREATE SCHEMA IF NOT EXISTS workspace.retail_bronze")
spark.sql("CREATE SCHEMA IF NOT EXISTS workspace.retail_silver")
spark.sql("CREATE SCHEMA IF NOT EXISTS workspace.retail_gold")
spark.sql("CREATE VOLUME IF NOT EXISTS workspace.retail_bronze.raw")

RAW_PATH = "/Volumes/workspace/retail_bronze/raw"
print(f"Upload the 11 CSV files to: {RAW_PATH}")

# COMMAND ----------

# DBTITLE 1,Ingest all 11 CSVs as raw Delta tables
from pyspark.sql import functions as F

TABLES = [
    "dim_campaigns", "dim_categories", "dim_customers", "dim_products",
    "dim_suppliers", "fact_inventory", "fact_leads", "fact_payments",
    "fact_returns", "fact_sales", "fact_sales_items",
]

for t in TABLES:
    df = (
        spark.read.format("csv")
        .option("header", "true")
        .option("inferSchema", "false")   # Bronze = untyped, exactly as received
        .load(f"{RAW_PATH}/{t}.csv")
        .withColumn("_ingest_ts", F.current_timestamp())
        .withColumn("_source_file", F.lit(f"{t}.csv"))
    )
    df.write.mode("overwrite").format("delta").saveAsTable(f"workspace.retail_bronze.{t}")
    print(f"bronze.{t:<18} {df.count():>8,} rows ingested")

# COMMAND ----------

# DBTITLE 1,Validation - row counts
# MAGIC %sql
# MAGIC SELECT 'dim_campaigns'    AS table_name, COUNT(*) AS rows FROM workspace.retail_bronze.dim_campaigns
# MAGIC UNION ALL SELECT 'dim_categories',   COUNT(*) FROM workspace.retail_bronze.dim_categories
# MAGIC UNION ALL SELECT 'dim_customers',    COUNT(*) FROM workspace.retail_bronze.dim_customers
# MAGIC UNION ALL SELECT 'dim_products',     COUNT(*) FROM workspace.retail_bronze.dim_products
# MAGIC UNION ALL SELECT 'dim_suppliers',    COUNT(*) FROM workspace.retail_bronze.dim_suppliers
# MAGIC UNION ALL SELECT 'fact_inventory',   COUNT(*) FROM workspace.retail_bronze.fact_inventory
# MAGIC UNION ALL SELECT 'fact_leads',       COUNT(*) FROM workspace.retail_bronze.fact_leads
# MAGIC UNION ALL SELECT 'fact_payments',    COUNT(*) FROM workspace.retail_bronze.fact_payments
# MAGIC UNION ALL SELECT 'fact_returns',     COUNT(*) FROM workspace.retail_bronze.fact_returns
# MAGIC UNION ALL SELECT 'fact_sales',       COUNT(*) FROM workspace.retail_bronze.fact_sales
# MAGIC UNION ALL SELECT 'fact_sales_items', COUNT(*) FROM workspace.retail_bronze.fact_sales_items
# MAGIC ORDER BY table_name
