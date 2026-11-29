# Warsaw Flight Reliability & Delay Radar (`WAW` & `WMI`)

> **Course:** Big Data Analytics in the AI Era (University of Warsaw, Winter 2026–2027)  
> **Platform:** Databricks Free Edition (Unity Catalog Volumes + Delta Lake + PySpark/SQL + Databricks Dashboards + Databricks Genie)

An end-to-end Medallion Lakehouse and AI analytics project analyzing flight delays, airline/route punctuality, and weather resilience at **Warsaw Chopin (`WAW` / `EPWA`)** and **Warsaw Modlin (`WMI` / `EPMO`)**.

See [project_instructions_course_guidelines.md](project_instructions_course_guidelines.md) for engineering standards, [project_idea_warsaw_flight_reliability_delay_radar.md](project_idea_warsaw_flight_reliability_delay_radar.md) for full analytical scope, [docs/01_data_discovery.md](docs/01_data_discovery.md) for data discovery, and **[docs/02_silver_handover.md](docs/02_silver_handover.md)** for the verified 3-year Silver layer handover (start here for Gold, Semantic Layer, BI & Genie).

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

## Team Collaboration & Setup Guide (Databricks Free Edition + GitHub)

### How We Collaborate on Databricks Free Edition
Databricks Free Edition workspaces are **per-user** (multiple user accounts cannot be invited into a single Free Edition workspace). To collaborate smoothly without stepping on each other's toes:

* **GitHub = Single Source of Truth for Code:** All ingestion scripts, SQL/PySpark pipelines, semantic definitions, and docs live in `https://github.com/giangh14cqt/warsaw-flight-reliability-delay`.
* **Dev Workspaces (1 per teammate):** Each teammate creates their own Databricks Free Edition workspace, connects this GitHub repo via **Git Folders**, and runs [notebooks/00_databricks_setup.sql](notebooks/00_databricks_setup.sql). Because every script targets the exact same Unity Catalog names (`workspace.bronze.*`, `workspace.silver.*`, `workspace.gold.*`), any code you write works identically in every teammate's workspace.
* **Fast Local/Dev Testing:** Always develop and test with `DEV_MODE=true` (1–7 day sample) so any teammate can reproduce Bronze → Silver → Gold tables in seconds.
* **Demo / Production Workspace (1 designated workspace):** One team member's workspace hosts the full multi-GB historical backfill, the final **Databricks Dashboard**, and the **Databricks Genie** space for the live presentation. After PRs merge into `main`, pull `main` and run the pipeline there.

### 1. Local Setup
```bash
git clone https://github.com/giangh14cqt/warsaw-flight-reliability-delay.git
cd warsaw-flight-reliability-delay
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

### 2. Connect GitHub to Databricks (Git Folders)
1. Accept the collaborator invite to the GitHub repo.
2. In your **Databricks Free Edition** workspace, go to **Settings → Linked accounts** and connect your GitHub account (via OAuth or a GitHub Personal Access Token).
3. In **Workspace → Users → `<your-email>`**, click **Create → Git folder**, paste `https://github.com/giangh14cqt/warsaw-flight-reliability-delay`, and clone it.
4. Run [notebooks/00_databricks_setup.sql](notebooks/00_databricks_setup.sql) once in the Databricks SQL Editor to create:
   * `workspace.bronze`, `workspace.silver`, `workspace.gold` schemas
   * `/Volumes/workspace/bronze/raw_landing` Unity Catalog Volume

### 3. Databricks CLI Setup (Run Commands Locally or from Antigravity)
To run Unity Catalog commands, upload files to Volumes, query SQL, or deploy jobs from your terminal or Antigravity:

1. **Install the modern Databricks CLI (v1.0.0+)** *(do **not** install the legacy `pip install databricks-cli` package)*:
   * **macOS (Homebrew):**
     ```bash
     brew tap databricks/tap
     brew install databricks
     ```
   * **Windows (WinGet):**
     ```powershell
     winget install Databricks.DatabricksCLI
     ```
   * **Linux / macOS fallback (curl):**
     ```bash
     curl -fsSL https://raw.githubusercontent.com/databricks/setup-cli/main/install.sh | sh
     ```
   Verify installation:
   ```bash
   databricks --version   # should be >= 1.0.0
   ```

2. **Authenticate via OAuth** (no Personal Access Token needed; use the shared profile name `uw-bigdata` so team commands stay copy-pasteable):
   ```bash
   databricks auth login --host https://<your-workspace-url> --profile uw-bigdata
   ```
   A browser window will open to sign in to your Databricks Free Edition workspace and save credentials to `~/.databrickscfg`.

3. **Verify your connection & Medallion setup:**
   ```bash
   databricks current-user me --profile uw-bigdata
   databricks schemas list workspace --profile uw-bigdata
   databricks volumes list workspace bronze --profile uw-bigdata
   ```
   You should see `workspace.bronze`, `workspace.silver`, `workspace.gold`, and the volume `workspace.bronze.raw_landing`.

4. *(Optional, for Antigravity users)* Install the **Databricks** plugin from the Antigravity Marketplace so the agent can use Databricks CLI, Jobs, Pipelines, Dashboards, and Genie skills directly with `--profile uw-bigdata`.

### 4. Day-to-Day Git & Sync Workflow
* **Never push directly to `main`** once the team starts building.
* **Branch per task:** Create a feature branch (e.g., `feat/ingest-metar`, `feat/silver-weather-join`).
* **Test before PR:** Verify your changes with `DEV_MODE=true` (and confirm `git status` does not include raw data or `.env`).
* **Merge via Pull Request:** Open a PR on GitHub for a teammate to review and merge into `main`.
* **Sync Databricks after a merge:** In Databricks **Git Folders**, click the branch name → switch to `main` → click **Pull** (or run `git pull origin main` locally) before starting your next branch.
