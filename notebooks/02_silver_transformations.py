# Databricks notebook source
# MAGIC %md
# MAGIC # 02 — Silver Layer Transformations & As-Of Weather Join
# MAGIC
# MAGIC Runs all Silver SQL models in order:
# MAGIC 1. `workspace.silver.weather_parsed`
# MAGIC 2. `workspace.silver.eurocontrol_delays_warsaw`
# MAGIC 3. `workspace.silver.flights_cleaned`
# MAGIC 4. `workspace.silver.flights_with_weather`
# MAGIC 5. `workspace.silver.pipeline_quality_log`

# COMMAND ----------

from pathlib import Path

cwd = Path.cwd()
repo_root = cwd.parent if cwd.name == "notebooks" else cwd
silver_dir = repo_root / "src" / "silver"

sql_files = sorted(silver_dir.glob("*.sql"))
print("Found Silver SQL scripts:", [f.name for f in sql_files])

for sql_file in sql_files:
    print(f"\n=== Running {sql_file.name} ===")
    raw_lines = [
        ln for ln in sql_file.read_text(encoding="utf-8").splitlines()
        if not ln.strip().startswith("--")
    ]
    cleaned_sql = "\n".join(raw_lines)
    for stmt in [s.strip() for s in cleaned_sql.split(";") if s.strip()]:
        spark.sql(stmt)
    print(f"Completed {sql_file.name}")

# COMMAND ----------

display(spark.sql("SELECT * FROM workspace.silver.pipeline_quality_log"))
