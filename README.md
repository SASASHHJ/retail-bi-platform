# Retail Business Intelligence Platform

An end-to-end Business Intelligence platform built during a Business Intelligence internship at **Billcom Consulting** (ESPRIT, 2026). It turns 11 raw CSV extracts from a multi-channel retailer into a governed, query-able analytics platform with an executive dashboard.

**Stack:** PostgreSQL · Databricks (PySpark / Delta Lake) · Power BI (DAX)

![Architecture](screenshots/5_Architecture_Diagrams/End_to_End_Architecture.png)

---

## Overview

A Japanese multi-channel retailer (stores, website, mobile app across 10 cities) provided its 2023–2025 activity as 11 undocumented CSV files — 230,000+ records with no keys and no consistency guarantees. This project builds the full data value chain on top of that data:

1. **Profiling & data quality** — row counts, key uniqueness, referential integrity, anomalies.
2. **PostgreSQL data warehouse** — normalized schema with full primary/foreign-key constraints, validated loads.
3. **Databricks medallion pipeline** — Bronze (raw) → Silver (clean & flagged) → Gold (business-ready) in PySpark on Delta Lake.
4. **Power BI dashboard** — a star-schema model, 30 DAX measures, and a 6-page executive dashboard.
5. **Findings & recommendations** — the insights that matter to management.

## Repository structure

```
retail-bi-platform/
├── data/           # 11 source CSV files (5 dimensions + 6 facts)
├── sql/            # PostgreSQL: schema, import, validation, analysis/KPIs
├── databricks/     # PySpark notebooks: Bronze / Silver / Gold medallion pipeline
├── powerbi/        # 30 DAX measures + dashboard build guide
├── screenshots/    # Dashboard charts, pipeline, SQL, diagrams
└── docs/           # Internship report (DOCX/PDF) + defense presentation
```

## The medallion pipeline (in plain words)

Like a kitchen: **raw groceries → washed & chopped → the finished dish.**

| Layer | Notebook | What it does |
|-------|----------|--------------|
| **Bronze** | `databricks/01_bronze_ingestion.py` | Loads all 11 CSVs into Delta, exactly as received, with lineage columns. |
| **Silver** | `databricks/02_silver_cleaning.py` | Typing, deduplication, and referential-integrity flags (e.g. `is_unmapped_product`). |
| **Gold** | `databricks/03_gold_business_tables.py` | Business-ready aggregates + a `kpi_summary` table that reconciles with the dashboard. |

## Key findings

- **Net revenue 48.6M** at **30.1% gross margin**, but growth is flat (**+1.3% YoY**).
- **89.6% of revenue** comes from the **Corporate** segment — the #1 concentration risk.
- **68.5% of revenue lines** reference products **absent from the catalog** — a governance gap.
- **2.63M** of revenue stuck in **failed / pending payments** — recoverable.
- **54% of returned units** cite **quality causes** — an upstream supplier problem.
- Advertising returns **~55× spend**, led by Instagram, but the conversion cycle is 44 days.

## How to reproduce

1. **Database** — create a PostgreSQL database and run the scripts in `sql/` in order (`01` → `04`), loading the files in `data/`.
2. **Pipeline** — import the notebooks in `databricks/` into a Databricks workspace, upload the CSVs to a volume, and run Bronze → Silver → Gold.
3. **Dashboard** — connect Power BI to the database (or the Gold tables), then build the model and measures using `powerbi/PowerBI_build_guide.md` and `powerbi/DAX_measures.txt`.

## Author

**Amir Jabeur** — Business Intelligence Engineering student, ESPRIT.
Internship at Billcom Consulting, July–August 2026.
