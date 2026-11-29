# Project Instructions & Engineering Guidelines

> **Course:** Big Data Analytics in the AI Era (University of Warsaw, Winter 2026–2027)  
> **Instructor:** Piotr Menclewicz  

This document serves as the source of truth and engineering reference for the project team.

---

## 1. Core Objective & Grading Criteria

Our goal is to build an end-to-end, industry-grade Big Data & AI analytics solution that solves a real-world problem and can be showcased in technical interviews.

Every engineering and design decision must align with the **four grading criteria**:
1. **Solves an Actual Problem:** Insights must be actionable and valuable to real users (not just textbook charts).
2. **Robust Approach:** Handle messy real-world data properly (schema drift, nulls, deduplication, timezones, data quality checks).
3. **Scalability (Big Data):** Design pipelines for multi-GB datasets using partitioned storage and distributed compute—avoid single-machine in-memory bottlenecks.
4. **Quality of Presentation:** Business-first storytelling backed by a live demo (BI dashboard and/or AI agent) and clear architecture walkthrough.

---

## 2. Target Architecture (Medallion Stack)

All data pipelines must follow the course's modern data analytics value chain:

```text
[Sources] ──▶ [Bronze: Raw] ──▶ [Silver: Cleaned] ──▶ [Gold: Business Aggregates] ──▶ [Semantic Layer] ──▶ [Consumption: BI & AI]
```

* **Ingestion & Bronze Layer:** Land raw data as-is (Parquet / Delta / BigQuery raw tables) partitioned by date (`year`, `month`, or `flight_date`). Never mutate raw source data.
* **Silver Layer:** Clean, deduplicate, standardize schemas, normalize all timestamps to **UTC**, resolve entity IDs (e.g., ICAO/IATA codes), and perform large-scale joins (e.g., flights + weather).
* **Gold Layer:** Build business-ready fact and dimension tables (star schema) optimized for fast analytical queries and BI consumption.
* **Semantic Layer:** Define consistent business metrics, table descriptions, column glossaries, and SQL views/YAML definitions so dashboards and downstream analytics tools interpret KPIs identically.
* **Consumption Layer:**
  * **BI / Analytics:** Interactive dashboard answering core user questions.
  * **AI / Conversational Analytics:** Text-to-SQL or AI chat agent grounded in the Semantic Layer / Gold tables.

---

## 3. Recommended Tech Stack

* **Data Warehouse / Lakehouse:** Google BigQuery and/or Databricks (Free Edition / Apache Spark).
* **Processing & Transformation:** SQL, Python, PySpark (or dbt if used for SQL transformations).
* **Storage Formats:** Parquet / Delta Lake (partitioned and clustered/Z-ordered on frequent filter keys).
* **BI & Visualization:** Looker Studio, Power BI, Streamlit, or Databricks Dashboards.
* **AI Layer:** Databricks Genie, BigQuery Conversational Analytics, or a lightweight Python LLM agent (e.g., LangChain / OpenAI / Gemini API) querying the Gold/Semantic layer.

---

## 4. Repository Structure

```text
.
├── PROJECT_INSTRUCTIONS.md   # Course rules, architecture, and engineering guidelines
├── PROJECT_IDEA.md           # Problem statement, datasets, and analytical scope
├── README.md                 # Setup, run instructions, and presentation links
├── .env.example              # Template for API keys / cloud credentials (never commit .env)
├── docs/                     # Architecture diagrams, data dictionary, presentation slides
├── src/
│   ├── ingestion/            # Scripts to download/extract raw data into Bronze
│   ├── bronze/               # Raw schema definitions & landing loaders
│   ├── silver/               # Cleaning, deduplication, enrichment, and weather joins
│   ├── gold/                 # Business aggregates and star-schema models
│   └── quality/              # Data quality checks & validation tests
├── semantic/                 # Metric definitions, table metadata, and semantic views
├── app/                      # BI app / Streamlit UI / Conversational AI agent
└── notebooks/                # Exploratory data analysis (EDA) & prototyping
```

---

## 5. Engineering & Coding Standards

When writing or modifying code in this repository, follow these guidelines:
1. **Scale-First Mindset:** Write transformations in SQL, PySpark, or BigQuery-compatible SQL. Do not load multi-GB files into local `pandas` DataFrames unless explicitly working on a small aggregated Gold table or a sampled dev subset.
2. **Idempotency:** All ingestion and transformation jobs must be safely re-runnable without duplicating records (use `MERGE`, `CREATE OR REPLACE`, or partition overwrites).
3. **Sample-First Development:** Support a `--sample` or `DEV_MODE` flag to test pipelines on a 1–7 day slice before running full historical backfills.
4. **Document Data Quality Issues:** Whenever handling edge cases (missing fields, schema changes, corrupt rows, timezone shifts), add inline comments and log metrics (rows in vs. rows out) so we can highlight them in the final presentation.
5. **Security & Secrets:** Never hardcode credentials, GCP keys, Databricks tokens, or API keys. Read everything from environment variables.
6. **Semantic Clarity:** Every Gold table and column must have clear naming and descriptions to ensure consistent reporting and accurate downstream queries.

---

## 6. Project Milestones Checklist

- [ ] **Phase 1 – Scoping & Ingestion:** Finalize date range, verify data downloads (Flights + Delays + Weather), and land Bronze tables.
- [ ] **Phase 2 – Silver Pipeline:** Clean schemas, standardize airports/timestamps, parse weather features, and run the flight-to-weather temporal join.
- [ ] **Phase 3 – Gold & Semantic Layer:** Build KPI tables, validate data quality, and document metric definitions.
- [ ] **Phase 4 – Consumption (BI + AI):** Build the interactive dashboard and connect the conversational analytics agent.
- [ ] **Phase 5 – Presentation:** Prepare a business-focused pitch deck highlighting the problem, data engineering challenges solved, scalability benchmarks, and live demo.