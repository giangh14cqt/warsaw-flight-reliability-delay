-- delay rate by airport, direction, weekday and local hour
-- no flight_year on purpose: pooling 3 years keeps the heatmap cells big enough

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE TABLE workspace.gold.hourly_risk_matrix
CLUSTER BY (warsaw_airport_iata, day_of_week_num, local_hour)
COMMENT 'Delay rate by airport, direction, weekday and local hour'
AS
SELECT
  warsaw_airport_iata,
  flight_direction,
  day_of_week_num,
  day_of_week_name,
  is_weekend,
  local_hour,
  COUNT(*) AS flight_count,
  SUM(CASE WHEN is_delayed_15m THEN 1 ELSE 0 END) AS delayed_15m_count,
  SUM(CASE WHEN is_severe_delay_60m THEN 1 ELSE 0 END) AS severe_delay_60m_count,
  ROUND(SUM(est_delay_min), 2) AS total_delay_min,
  ROUND(100.0 - AVG(CAST(is_delayed_15m AS DOUBLE)) * 100.0, 2) AS otp_pct,
  ROUND(AVG(CAST(is_delayed_15m AS DOUBLE)) * 100.0, 2) AS delay_15m_rate_pct,
  ROUND(AVG(CAST(is_severe_delay_60m AS DOUBLE)) * 100.0, 2) AS severe_delay_60m_rate_pct,
  ROUND(AVG(est_delay_min), 2) AS avg_delay_min,
  ROUND(PERCENTILE(est_delay_min, 0.9), 2) AS p90_delay_min,
  COUNT(*) >= 30 AS is_reliable_sample
FROM workspace.silver.flights_with_weather
WHERE is_commercial_flight = TRUE
  AND est_delay_min IS NOT NULL
  AND local_hour IS NOT NULL
GROUP BY
  warsaw_airport_iata,
  flight_direction,
  day_of_week_num,
  day_of_week_name,
  is_weekend,
  local_hour;
