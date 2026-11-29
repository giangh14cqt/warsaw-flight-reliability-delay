# Databricks notebook source
# MAGIC %md
# MAGIC # 01 — Bronze Ingestion & Delta Table Load
# MAGIC
# MAGIC Downloads raw public datasets directly into `/Volumes/workspace/bronze/raw_landing`
# MAGIC and materializes the Bronze Delta tables (`workspace.bronze.*`).
# MAGIC
# MAGIC - Set `DEV_MODE = true` for a fast 1-month sample test (`2025-06`).
# MAGIC - Set `DEV_MODE = false` to run the full 3-year backfill (`2023-01` → `2025-12`).

# COMMAND ----------

dbutils.widgets.dropdown("DEV_MODE", "true", ["true", "false"], "Dev Mode (Sample Only)")
dbutils.widgets.text("START_YEAR", "2023", "Start Year (Full Mode)")
dbutils.widgets.text("END_YEAR", "2025", "End Year (Full Mode)")

dev_mode = dbutils.widgets.get("DEV_MODE").lower() == "true"
start_year = int(dbutils.widgets.get("START_YEAR"))
end_year = int(dbutils.widgets.get("END_YEAR"))
print(f"Running Bronze pipeline | DEV_MODE={dev_mode} | years={start_year}..{end_year}")

# COMMAND ----------

import os
import sys
from pathlib import Path

# Ensure repo root is on sys.path when running from Databricks Git Folders
cwd = Path.cwd()
repo_root = cwd.parent if cwd.name == "notebooks" else cwd
if str(repo_root) not in sys.path:
    sys.path.insert(0, str(repo_root))

from src.config import load_config
from src.ingestion.ingest_eurocontrol_delays import ingest_eurocontrol_delays
from src.ingestion.ingest_opdi_flights import ingest_opdi_flights
from src.ingestion.ingest_weather_metar import ingest_weather_metar

cfg = load_config()
print("Target Volume:", cfg.volume_raw)

# COMMAND ----------

# 1. Ingest OPDI v002 Flight Lists (Parquet)
opdi_stats = ingest_opdi_flights(
    start_ym="202506" if dev_mode else f"{start_year}01",
    end_ym="202506" if dev_mode else f"{end_year}12",
    volume_root=cfg.volume_raw,
)
print("OPDI:", opdi_stats)

# 2. Ingest EUROCONTROL Airport Arrival ATFM Delays (CSV)
ec_stats = ingest_eurocontrol_delays(
    start_year=2025 if dev_mode else start_year,
    end_year=2025 if dev_mode else end_year,
    volume_root=cfg.volume_raw,
)
print("Eurocontrol:", ec_stats)

# 3. Ingest IEM METAR Observations for EPWA & EPMO (CSV)
metar_stats = ingest_weather_metar(
    start_year=start_year,
    end_year=end_year,
    volume_root=cfg.volume_raw,
    sample=dev_mode,
)
print("METAR:", metar_stats)

# COMMAND ----------

# Execute Bronze Delta Table SQL loaders (strip -- comments before splitting on ;)
sql_path = repo_root / "src" / "bronze" / "load_bronze_tables.sql"
raw_lines = [
    ln
    for ln in sql_path.read_text(encoding="utf-8").splitlines()
    if not ln.strip().startswith("--")
]
cleaned_sql = "\n".join(raw_lines)

for stmt in [s.strip() for s in cleaned_sql.split(";") if s.strip()]:
    first_line = stmt.splitlines()[0].strip()
    print("Executing:", first_line[:80])
    spark.sql(stmt)

# COMMAND ----------

# Verify Bronze table counts
display(
    spark.sql(
        """
        SELECT 'workspace.bronze.opdi_flights' AS table_name, COUNT(*) AS row_count FROM workspace.bronze.opdi_flights
        UNION ALL
        SELECT 'workspace.bronze.eurocontrol_apt_dly', COUNT(*) FROM workspace.bronze.eurocontrol_apt_dly
        UNION ALL
        SELECT 'workspace.bronze.weather_metar', COUNT(*) FROM workspace.bronze.weather_metar
        """
    )
)
