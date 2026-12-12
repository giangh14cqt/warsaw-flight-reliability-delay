-- otp by airport, direction, route, airline and month
-- commercial flights with a delay estimate only

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE TABLE workspace.gold.route_reliability
CLUSTER BY (warsaw_airport_iata, flight_year, flight_month)
COMMENT 'Monthly OTP by Warsaw airport, direction, route and airline'
AS
SELECT
  warsaw_airport_iata,
  warsaw_airport_icao,
  flight_direction,
  counterpart_icao,
  carrier_icao,
  flight_year,
  flight_month,
  COUNT(*) AS flight_count,
  SUM(CASE WHEN is_delayed_15m THEN 1 ELSE 0 END) AS delayed_15m_count,
  SUM(CASE WHEN is_severe_delay_60m THEN 1 ELSE 0 END) AS severe_delay_60m_count,
  ROUND(SUM(est_delay_min), 2) AS total_delay_min,
  ROUND(100.0 - AVG(CAST(is_delayed_15m AS DOUBLE)) * 100.0, 2) AS otp_pct,
  ROUND(AVG(CAST(is_delayed_15m AS DOUBLE)) * 100.0, 2) AS delay_15m_rate_pct,
  ROUND(AVG(CAST(is_severe_delay_60m AS DOUBLE)) * 100.0, 2) AS severe_delay_60m_rate_pct,
  ROUND(AVG(est_delay_min), 2) AS avg_delay_min,
  ROUND(PERCENTILE(est_delay_min, 0.5), 2) AS median_delay_min,
  ROUND(PERCENTILE(est_delay_min, 0.9), 2) AS p90_delay_min,
  ROUND(AVG(excess_flight_min), 2) AS avg_excess_flight_min,
  COUNT(*) >= 30 AS is_reliable_sample
FROM workspace.silver.flights_with_weather
WHERE is_commercial_flight = TRUE
  AND est_delay_min IS NOT NULL
  AND counterpart_icao IS NOT NULL
  AND carrier_icao IS NOT NULL
GROUP BY
  warsaw_airport_iata,
  warsaw_airport_icao,
  flight_direction,
  counterpart_icao,
  carrier_icao,
  flight_year,
  flight_month;
