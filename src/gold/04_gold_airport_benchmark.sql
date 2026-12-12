-- WAW vs WMI on the same destination, year and direction
-- is_reliable_sample is TRUE only when both airports have at least 30 scored flights

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE TABLE workspace.gold.airport_benchmark
CLUSTER BY (counterpart_icao, flight_year, warsaw_airport_iata)
COMMENT 'WAW vs WMI for destinations both airports actually fly'
AS
WITH per_airport_year AS (
  SELECT
    counterpart_icao,
    flight_year,
    flight_direction,
    warsaw_airport_iata,
    COUNT(*) AS airport_flights
  FROM workspace.silver.flights_with_weather
  WHERE is_commercial_flight = TRUE
    AND est_delay_min IS NOT NULL
    AND counterpart_icao IS NOT NULL
  GROUP BY counterpart_icao, flight_year, flight_direction, warsaw_airport_iata
),
overlapping_destinations AS (
  SELECT
    counterpart_icao,
    flight_year,
    flight_direction,
    MIN(airport_flights) >= 30 AS is_reliable_sample
  FROM per_airport_year
  GROUP BY counterpart_icao, flight_year, flight_direction
  HAVING COUNT(DISTINCT warsaw_airport_iata) = 2
)
SELECT
  f.counterpart_icao,
  f.warsaw_airport_iata,
  f.warsaw_airport_icao,
  f.flight_direction,
  f.flight_year,
  COUNT(*) AS flight_count,
  SUM(CASE WHEN f.is_delayed_15m THEN 1 ELSE 0 END) AS delayed_15m_count,
  SUM(CASE WHEN f.is_severe_delay_60m THEN 1 ELSE 0 END) AS severe_delay_60m_count,
  ROUND(SUM(f.est_delay_min), 2) AS total_delay_min,
  ROUND(100.0 - AVG(CAST(f.is_delayed_15m AS DOUBLE)) * 100.0, 2) AS otp_pct,
  ROUND(AVG(CAST(f.is_delayed_15m AS DOUBLE)) * 100.0, 2) AS delay_15m_rate_pct,
  ROUND(AVG(CAST(f.is_severe_delay_60m AS DOUBLE)) * 100.0, 2) AS severe_delay_60m_rate_pct,
  ROUND(AVG(f.est_delay_min), 2) AS avg_delay_min,
  ROUND(PERCENTILE(f.est_delay_min, 0.5), 2) AS median_delay_min,
  ROUND(PERCENTILE(f.est_delay_min, 0.9), 2) AS p90_delay_min,
  o.is_reliable_sample
FROM workspace.silver.flights_with_weather f
INNER JOIN overlapping_destinations o
  ON f.counterpart_icao = o.counterpart_icao
 AND f.flight_year = o.flight_year
 AND f.flight_direction = o.flight_direction
WHERE f.is_commercial_flight = TRUE
  AND f.est_delay_min IS NOT NULL
GROUP BY
  f.counterpart_icao,
  f.warsaw_airport_iata,
  f.warsaw_airport_icao,
  f.flight_direction,
  f.flight_year,
  o.is_reliable_sample;
