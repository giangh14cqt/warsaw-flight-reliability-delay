-- basic checks for the gold tables. result is one row in pipeline_quality_log

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE TABLE workspace.gold.pipeline_quality_log
COMMENT 'Row counts and simple checks for the gold tables'
AS
WITH counts AS (
  SELECT
    (SELECT COUNT(*) FROM workspace.gold.route_reliability) AS route_reliability_rows,
    (SELECT COUNT(*) FROM workspace.gold.weather_delay_impact) AS weather_delay_impact_rows,
    (SELECT COUNT(*) FROM workspace.gold.hourly_risk_matrix) AS hourly_risk_matrix_rows,
    (SELECT COUNT(*) FROM workspace.gold.airport_benchmark) AS airport_benchmark_rows,
    (SELECT COUNT(*) FROM workspace.gold.airport_atfm_causes_monthly) AS airport_atfm_causes_monthly_rows
),
otp_bounds AS (
  SELECT
    (SELECT COUNT(*) FROM workspace.gold.route_reliability
      WHERE otp_pct IS NULL OR otp_pct < 0 OR otp_pct > 100) AS route_otp_out_of_bounds,
    (SELECT COUNT(*) FROM workspace.gold.weather_delay_impact
      WHERE otp_pct IS NULL OR otp_pct < 0 OR otp_pct > 100) AS weather_otp_out_of_bounds,
    (SELECT COUNT(*) FROM workspace.gold.hourly_risk_matrix
      WHERE otp_pct IS NULL OR otp_pct < 0 OR otp_pct > 100) AS hourly_otp_out_of_bounds,
    (SELECT COUNT(*) FROM workspace.gold.airport_benchmark
      WHERE otp_pct IS NULL OR otp_pct < 0 OR otp_pct > 100) AS benchmark_otp_out_of_bounds
),
null_keys AS (
  SELECT
    (SELECT COUNT(*) FROM workspace.gold.route_reliability
      WHERE warsaw_airport_iata IS NULL OR warsaw_airport_icao IS NULL
         OR flight_direction IS NULL OR counterpart_icao IS NULL
         OR carrier_icao IS NULL OR flight_year IS NULL OR flight_month IS NULL) AS route_null_keys,
    (SELECT COUNT(*) FROM workspace.gold.weather_delay_impact
      WHERE warsaw_airport_iata IS NULL OR flight_direction IS NULL
         OR primary_weather_hazard IS NULL OR weather_severity_score IS NULL
         OR flight_year IS NULL) AS weather_null_keys,
    (SELECT COUNT(*) FROM workspace.gold.hourly_risk_matrix
      WHERE warsaw_airport_iata IS NULL OR flight_direction IS NULL
         OR day_of_week_num IS NULL OR day_of_week_name IS NULL
         OR local_hour IS NULL) AS hourly_null_keys,
    (SELECT COUNT(*) FROM workspace.gold.airport_benchmark
      WHERE warsaw_airport_iata IS NULL OR counterpart_icao IS NULL
         OR flight_direction IS NULL OR flight_year IS NULL) AS benchmark_null_keys,
    (SELECT COUNT(*) FROM workspace.gold.airport_atfm_causes_monthly
      WHERE warsaw_airport_iata IS NULL OR airport_icao IS NULL
         OR flight_year IS NULL OR flight_month IS NULL) AS atfm_null_keys
),
atfm_ranges AS (
  SELECT COUNT(*) AS atfm_bad_ranges
  FROM workspace.gold.airport_atfm_causes_monthly
  WHERE atfm_delayed_15m_pct IS NULL OR atfm_delayed_15m_pct < 0 OR atfm_delayed_15m_pct > 100
     OR weather_delay_share_pct IS NULL OR weather_delay_share_pct < 0 OR weather_delay_share_pct > 100
     OR total_atfm_delay_min < 0
)
SELECT
  current_timestamp() AS checked_at,
  'silver -> gold' AS stage,
  c.route_reliability_rows,
  c.weather_delay_impact_rows,
  c.hourly_risk_matrix_rows,
  c.airport_benchmark_rows,
  c.airport_atfm_causes_monthly_rows,
  (c.route_reliability_rows > 0
    AND c.weather_delay_impact_rows > 0
    AND c.hourly_risk_matrix_rows > 0
    AND c.airport_benchmark_rows > 0
    AND c.airport_atfm_causes_monthly_rows > 0) AS all_tables_non_empty,
  o.route_otp_out_of_bounds,
  o.weather_otp_out_of_bounds,
  o.hourly_otp_out_of_bounds,
  o.benchmark_otp_out_of_bounds,
  (o.route_otp_out_of_bounds = 0
    AND o.weather_otp_out_of_bounds = 0
    AND o.hourly_otp_out_of_bounds = 0
    AND o.benchmark_otp_out_of_bounds = 0) AS otp_pct_in_bounds,
  n.route_null_keys,
  n.weather_null_keys,
  n.hourly_null_keys,
  n.benchmark_null_keys,
  n.atfm_null_keys,
  (n.route_null_keys = 0
    AND n.weather_null_keys = 0
    AND n.hourly_null_keys = 0
    AND n.benchmark_null_keys = 0
    AND n.atfm_null_keys = 0) AS no_null_business_keys,
  a.atfm_bad_ranges,
  a.atfm_bad_ranges = 0 AS atfm_ranges_ok,
  CASE
    WHEN c.route_reliability_rows > 0
     AND c.weather_delay_impact_rows > 0
     AND c.hourly_risk_matrix_rows > 0
     AND c.airport_benchmark_rows > 0
     AND c.airport_atfm_causes_monthly_rows > 0
     AND o.route_otp_out_of_bounds = 0
     AND o.weather_otp_out_of_bounds = 0
     AND o.hourly_otp_out_of_bounds = 0
     AND o.benchmark_otp_out_of_bounds = 0
     AND n.route_null_keys = 0
     AND n.weather_null_keys = 0
     AND n.hourly_null_keys = 0
     AND n.benchmark_null_keys = 0
     AND n.atfm_null_keys = 0
     AND a.atfm_bad_ranges = 0
    THEN 'PASS'
    ELSE 'FAIL'
  END AS overall_status
FROM counts c
CROSS JOIN otp_bounds o
CROSS JOIN null_keys n
CROSS JOIN atfm_ranges a;
