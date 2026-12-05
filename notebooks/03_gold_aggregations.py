# Databricks notebook source
# MAGIC %md
# MAGIC # 03 - Gold tables
# MAGIC
# MAGIC Builds `workspace.gold` from silver, then the Genie metric view and the quality check.
# MAGIC Run `notebooks/02_silver_transformations` first.
# MAGIC The last cell fails if `overall_status` is not PASS.

# COMMAND ----------

from pathlib import Path

spark.sql("CREATE SCHEMA IF NOT EXISTS workspace.gold")

cwd = Path.cwd()
repo_root = cwd.parent if cwd.name == "notebooks" else cwd


def run_sql_file(path):
    print(f"\n=== Running {path.name} ===")
    raw_lines = [
        ln for ln in path.read_text(encoding="utf-8").splitlines()
        if not ln.strip().startswith("--")
    ]
    cleaned_sql = "\n".join(raw_lines)
    for stmt in [s.strip() for s in cleaned_sql.split(";") if s.strip()]:
        spark.sql(stmt)
    print(f"Completed {path.name}")


for sql_file in sorted((repo_root / "src" / "gold").glob("*.sql")):
    run_sql_file(sql_file)

run_sql_file(repo_root / "semantic" / "flight_metrics.sql")
run_sql_file(repo_root / "src" / "quality" / "gold_quality_checks.sql")

# COMMAND ----------

display(spark.sql("SELECT * FROM workspace.gold.pipeline_quality_log"))

# COMMAND ----------

display(spark.sql("""
SELECT 'route_reliability' AS table_name, COUNT(*) AS row_count
FROM workspace.gold.route_reliability
UNION ALL
SELECT 'weather_delay_impact', COUNT(*) FROM workspace.gold.weather_delay_impact
UNION ALL
SELECT 'hourly_risk_matrix', COUNT(*) FROM workspace.gold.hourly_risk_matrix
UNION ALL
SELECT 'airport_benchmark', COUNT(*) FROM workspace.gold.airport_benchmark
UNION ALL
SELECT 'airport_atfm_causes_monthly', COUNT(*) FROM workspace.gold.airport_atfm_causes_monthly
ORDER BY table_name
"""))

# COMMAND ----------

# same check as class 5: the metric view has to answer a grouped question
display(spark.sql("""
SELECT Airport, MEASURE(`Flights`) AS flights, MEASURE(`OTP pct`) AS otp_pct
FROM workspace.gold.flight_metrics
GROUP BY ALL
ORDER BY flights DESC
"""))

# COMMAND ----------

status = spark.sql("SELECT overall_status FROM workspace.gold.pipeline_quality_log").first()[0]
print(status)
assert status == "PASS", f"Gold DQ failed: overall_status={status}"
