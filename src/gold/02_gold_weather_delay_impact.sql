-- delay stats by airport, direction, weather hazard and year

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE TABLE workspace.gold.weather_delay_impact
CLUSTER BY (warsaw_airport_iata, flight_year, primary_weather_hazard)
COMMENT 'Delay KPIs by airport, direction, weather hazard and year'
AS
SELECT
  warsaw_airport_iata,
  flight_direction,
  primary_weather_hazard,
  weather_severity_score,
  flight_year,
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
  ROUND(AVG(visibility_km), 2) AS avg_visibility_km,
  ROUND(AVG(wind_speed_kt), 2) AS avg_wind_speed_kt,
  COUNT(*) >= 30 AS is_reliable_sample
FROM workspace.silver.flights_with_weather
WHERE is_commercial_flight = TRUE
  AND est_delay_min IS NOT NULL
  AND primary_weather_hazard IS NOT NULL
  AND weather_severity_score IS NOT NULL
GROUP BY
  warsaw_airport_iata,
  flight_direction,
  primary_weather_hazard,
  weather_severity_score,
  flight_year;
