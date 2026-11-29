# Warsaw Flight Reliability & Delay Radar (`WAW` & `WMI`)

> **Course:** Big Data Analytics in the AI Era (University of Warsaw, Winter 2026–2027)  
> **Platform:** Databricks Free Edition (Unity Catalog Volumes + Delta Lake + PySpark/SQL + Databricks Dashboards + Databricks Genie)

An end-to-end Medallion Lakehouse and AI analytics project analyzing flight delays, airline/route punctuality, and weather resilience at **Warsaw Chopin (`WAW` / `EPWA`)** and **Warsaw Modlin (`WMI` / `EPMO`)**.

See [project_instructions_course_guidelines.md](project_instructions_course_guidelines.md) for engineering standards and [project_idea_warsaw_flight_reliability_delay_radar.md](project_idea_warsaw_flight_reliability_delay_radar.md) for full analytical scope.

---

## Architecture

```text
[Public Sources: OpenSky, Eurocontrol, IEM METAR, Open-Meteo]
        │  (Python ingestion scripts)
        ▼
[Unity Catalog Volume: /Volumes/workspace/bronze/raw_landing]
        │
        ▼
[Bronze Delta Tables] ──▶ [Silver Delta Tables] ──▶ [Gold Delta Tables]
 (workspace.bronze.*)      (workspace.silver.*)       (workspace.gold.*)
                                                            │
                                                            ▼
                                               [Semantic Layer (/semantic)]
                                                            │
                                          ┌─────────────────┴─────────────────┐
                                          ▼                                   ▼
                               [Databricks Dashboard]                 [Databricks Genie]
```

> **Storage Rule:** Never commit raw or multi-GB datasets to GitHub. All raw/processed data lives in **Databricks Unity Catalog Volumes & Delta Lake**. Only code, SQL, docs, and tiny sample fixtures (`data/sample/`, < 2 MB) belong in Git.

---

## Repository Structure

```text
.
├── project_instructions_course_guidelines.md
├── project_idea_warsaw_flight_reliability_delay_radar.md
├── README.md
├── .env.example              # Copy to .env locally (never commit .env)
├── requirements.txt          # Local dev / ingestion dependencies
├── docs/                     # Architecture diagrams, data dictionary, pitch deck
├── data/
│   └── sample/               # Optional tiny 1–3 day fixtures for local unit tests
├── src/
│   ├── config.py             # Shared Unity Catalog & airport config
│   ├── ingestion/            # Idempotent scripts downloading raw data to Bronze Volume
│   ├── bronze/               # Raw Delta table loaders
│   ├── silver/               # Cleaning, UTC/DST normalization, METAR parsing, as-of joins
│   ├── gold/                 # KPI aggregates & star schema
│   └── quality/              # Data quality assertions & metrics logging
├── semantic/                 # KPI definitions, metric YAML/SQL views, column glossary
├── app/                      # BI/AI companion assets (Genie instructions / Streamlit)
└── notebooks/
    └── 00_databricks_setup.sql
```

---

## Team Setup Guide (Databricks Free Edition + GitHub)

### 1. Local Setup
```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

### 2. Connect GitHub to Databricks (Git Folders)
1. Push this repository to a shared GitHub repo and add all team members as collaborators.
2. In **Databricks Free Edition**, go to **Settings → Linked accounts** and connect your GitHub account (via OAuth or a GitHub Personal Access Token).
3. In **Workspace → Users → `<your-email>`**, click **Create → Git folder**, paste the GitHub repo URL, and clone it.
4. Run [notebooks/00_databricks_setup.sql](notebooks/00_databricks_setup.sql) once in the Databricks SQL Editor to create:
   * `workspace.bronze`, `workspace.silver`, `workspace.gold` schemas
   * `/Volumes/workspace/bronze/raw_landing` Unity Catalog Volume

### 3. Team Git Workflow
* Never push directly to `main` once the team starts building.
* Create a feature branch per task (e.g. `feat/ingest-metar`, `feat/silver-weather-join`).
* Test with `DEV_MODE=true` (1–7 day sample) before running full historical backfills.
* Open a Pull Request on GitHub for review before merging into `main`.
