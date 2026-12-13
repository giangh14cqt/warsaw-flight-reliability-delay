# Warsaw Flight Reliability & Delay Radar (`WAW` & `WMI`)

> **Course:** Big Data Analytics in the AI Era (University of Warsaw, Winter 2026–2027)  
> **Platform:** Databricks (Unity Catalog Volumes · Delta Lake · PySpark/SQL · Metric Views · AI/BI Dashboards · Databricks Genie)

An end-to-end Medallion Lakehouse and conversational AI analytics solution quantifying historical flight punctuality, airline/route reliability, cascading time-of-day delays, and weather vulnerability across **Warsaw Chopin (`WAW` / `EPWA`)** and **Warsaw Modlin (`WMI` / `EPMO`)** over **3 full years (`2023–2025`)**.

---

## Key Deliverables

* **Presentation Deck:** [docs/Warsaw_Flight_Reliability_Radar.pptx](docs/Warsaw_Flight_Reliability_Radar.pptx) *(generated via [docs/build_presentation.py](docs/build_presentation.py))*
* **Data Discovery & Dual-Delay Methodology:** [docs/01_data_discovery.md](docs/01_data_discovery.md)
* **Semantic Layer & KPI Glossary:** [semantic/flight_metrics.sql](semantic/flight_metrics.sql) · [semantic/kpi_glossary.md](semantic/kpi_glossary.md)
* **BI Dashboard & Genie Deployment:** [app/README.md](app/README.md) · [app/deploy_step5.py](app/deploy_step5.py)
* **Project Scope & Guidelines:** [project_idea_warsaw_flight_reliability_delay_radar.md](project_idea_warsaw_flight_reliability_delay_radar.md) · [project_instructions_course_guidelines.md](project_instructions_course_guidelines.md)

---

## Architecture (Medallion Stack)

```text
[Public Sources: EUROCONTROL/OpenSky OPDI · EUROCONTROL ATFM · IEM METAR]
        │  (Idempotent Python ingestion scripts)
        ▼
[Unity Catalog Volume: /Volumes/workspace/bronze/raw_landing]
        │
        ▼
[Bronze Delta Tables] ──▶ [Silver Delta Tables] ──▶ [Gold Delta Tables]
 (workspace.bronze.*)      (workspace.silver.*)       (workspace.gold.*)
                                                            │
                                                            ▼
                                            [Semantic Layer: flight_metrics]
                                                            │
                                          ┌─────────────────┴─────────────────┐
                                          ▼                                   ▼
                             [Databricks AI/BI Dashboard]             [Databricks Genie]
```

> **Big Data Storage Practice:** Raw multi-GB Parquet/CSV datasets are stored in **Databricks Unity Catalog Volumes & Delta Lake**, never committed to Git. Only source code, SQL, documentation, and tiny 7-day test fixtures (`data/sample/`, ~565 KB) live in this repository.

---

## Verified 3-Year Scale & Results (`2023-01-01` → `2025-12-31`)

| Layer | Unity Catalog Table / View | Verified Rows | Description |
|---|---|---:|---|
| Bronze | `workspace.bronze.opdi_flights` | **46,416,928** | 36 monthly OPDI v002 Parquet files (~1.5 GB compressed) |
| Bronze | `workspace.bronze.eurocontrol_apt_dly` | **302,010** | Official daily airport arrival ATFM delays by cause |
| Bronze | `workspace.bronze.weather_metar` | **105,174** | 30-min runway METAR weather observations (`EPWA`, `EPMO`) |
| Silver | `workspace.silver.flights_with_weather` | **594,771** | Cleaned Warsaw flights (`346,701` delay-scored) · **100% METAR & ATFM match** |
| Gold | `workspace.gold.route_reliability` | **16,044** | Monthly OTP, avg/median/P90 & severe delay rates by route & carrier |
| Gold | `workspace.gold.hourly_risk_matrix` | **596** | Delay probability by airport, weekday, and `Europe/Warsaw` local hour |
| Gold | `workspace.gold.airport_benchmark` | **384** | Head-to-head `WAW` vs. `WMI` comparison on shared destinations |
| Gold | `workspace.gold.weather_delay_impact` | **109** | Delay impact segmented by weather hazard & severity score |
| Gold | `workspace.gold.airport_atfm_causes_monthly` | **72** | Monthly official EUROCONTROL ATFM minutes by cause (36 mo × 2 airports) |
| Semantic | `workspace.gold.flight_metrics` | **346,701** | Governed Databricks Metric View (**WAW:** 70.4% OTP · **WMI:** 69.4% OTP) |
| Quality | `workspace.gold.pipeline_quality_log` | **PASS** | Automated non-empty, null-key, and OTP/ATFM bounds validation |

### Engineering & Analytical Highlights
* **46.4M-Row Schema Drift Rescue:** Coalesced Sept 2025 Parquet `TIMESTAMP_NTZ → TIMESTAMP` and `id` width drift from `_rescued_data` in [load_bronze_tables.sql](src/bronze/load_bronze_tables.sql) with zero lost rows.
* **30x+ As-Of Range-Join Optimization:** Replaced a ~31B-pair naive temporal join with a 2-hour bucket Hash Equi-Join in [04_silver_flights_with_weather.sql](src/silver/04_silver_flights_with_weather.sql), reducing runtime from >5 min to **9.9 seconds** at **100.00%** match coverage.
* **Weather Vulnerability (`WAW` vs. `WMI`):** Snow/Ice raises >15-minute delay rates from **28.6% → 52.0%** at `WAW` and **29.6% → 56.2%** at `WMI`; Thunderstorms hit `WMI` much harder (**56.8%** delayed, **42.5m** avg, **103m** P90) than `WAW` (**44.2%**, **21.2m**, **49m**).

---

## Repository Structure

```text
.
├── README.md
├── LICENSE
├── .env.example
├── requirements.txt
├── project_idea_warsaw_flight_reliability_delay_radar.md
├── project_instructions_course_guidelines.md
├── docs/
│   ├── 01_data_discovery.md                     # Verified endpoints, schemas & dual-delay methodology
│   ├── Warsaw_Flight_Reliability_Radar.pptx     # Final presentation slide deck
│   └── build_presentation.py                    # Reproducible slide generator
├── data/
│   └── sample/                                  # 7-day fixtures (~565 KB) for sample/unit testing
├── notebooks/
│   ├── 00_databricks_setup.sql                  # Unity Catalog schemas & raw landing Volume setup
│   ├── 01_bronze_ingestion_and_load.py          # Ingestion & Bronze Delta load (DEV_MODE widget)
│   ├── 02_silver_transformations.py             # Silver cleaning, METAR parsing & as-of weather join
│   └── 03_gold_aggregations.py                  # Gold KPIs, Metric View & DQ assertions
├── src/
│   ├── config.py                                # Shared Unity Catalog & Warsaw airport config
│   ├── ingestion/                               # Idempotent raw downloaders (OPDI, EUROCONTROL, METAR)
│   ├── bronze/                                  # Bronze Delta SQL loaders
│   ├── silver/                                  # Silver SQL models + Bronze→Silver audit log
│   ├── gold/                                    # Gold star-schema & KPI SQL models
│   └── quality/                                 # Automated Gold data quality assertions
├── semantic/
│   ├── flight_metrics.sql                       # Governed Databricks Metric View (YAML)
│   └── kpi_glossary.md                          # Standardized business KPI definitions
└── app/
    ├── README.md                                # Dashboard & Genie deployment guide and live links
    ├── deploy_step5.py                          # Idempotent Dashboard + Genie deployment script
    ├── warsaw_flight_reliability_dashboard.lvdash.json
    └── warsaw_flight_reliability_genie.json
```

---

## Reproducing the Pipeline on Databricks

1. **Bootstrap Unity Catalog:** Clone this repository into Databricks **Git Folders** and run [notebooks/00_databricks_setup.sql](notebooks/00_databricks_setup.sql).
2. **Bronze Layer:** Run [notebooks/01_bronze_ingestion_and_load.py](notebooks/01_bronze_ingestion_and_load.py) (`DEV_MODE = true` for a 1-month sample, or `false` for the full `2023–2025` backfill).
3. **Silver Layer:** Run [notebooks/02_silver_transformations.py](notebooks/02_silver_transformations.py).
4. **Gold, Semantic & QA Layer:** Run [notebooks/03_gold_aggregations.py](notebooks/03_gold_aggregations.py) (asserts `workspace.gold.pipeline_quality_log.overall_status = PASS`).
5. **Deploy BI Dashboard & Genie:**
   ```bash
   python3 app/deploy_step5.py --profile <your-databricks-profile> --warehouse-id <your-warehouse-id>
   ```
