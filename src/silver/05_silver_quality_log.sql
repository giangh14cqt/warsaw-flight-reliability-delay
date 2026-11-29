-- Silver 5: Pipeline Data Quality & Row-Audit Log
-- Logs rows in vs. rows out, drop rates, and temporal-join coverage across
-- Bronze -> Silver for observability and final presentation metrics.

USE CATALOG workspace;
USE SCHEMA silver;

CREATE OR REPLACE TABLE workspace.silver.pipeline_quality_log
COMMENT 'Automated Bronze-to-Silver row counts, filtering stats, and join coverage metrics'
AS
SELECT
  current_timestamp() AS checked_at,
  'opdi_flights -> flights_cleaned' AS stage,
  (SELECT COUNT(*) FROM workspace.bronze.opdi_flights) AS bronze_total_rows,
  (SELECT COUNT(*) FROM workspace.bronze.opdi_flights WHERE TRIM(adep) IN ('EPWA','EPMO') OR TRIM(ades) IN ('EPWA','EPMO')) AS bronze_warsaw_rows,
  (SELECT COUNT(*) FROM workspace.silver.flights_cleaned) AS silver_rows,
  (SELECT COUNT(*) FROM workspace.silver.flights_cleaned WHERE is_commercial_flight) AS silver_commercial_rows,
  (SELECT COUNT(*) FROM workspace.silver.flights_cleaned WHERE est_delay_min IS NOT NULL) AS silver_with_delay_est_rows,
  ROUND(
    100.0 * (SELECT COUNT(*) FROM workspace.silver.flights_with_weather WHERE metar_obs_utc_ts IS NOT NULL)
    / NULLIF((SELECT COUNT(*) FROM workspace.silver.flights_with_weather), 0),
    2
  ) AS metar_asof_match_pct,
  ROUND(
    100.0 * (SELECT COUNT(*) FROM workspace.silver.flights_with_weather WHERE daily_ec_arrivals IS NOT NULL)
    / NULLIF((SELECT COUNT(*) FROM workspace.silver.flights_with_weather), 0),
    2
  ) AS eurocontrol_daily_match_pct;
