-- official Eurocontrol ATFM minutes by month
-- kept separate from airport_benchmark (different grain)

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE TABLE workspace.gold.airport_atfm_causes_monthly
CLUSTER BY (warsaw_airport_iata, flight_year, flight_month)
COMMENT 'Monthly ATFM delay minutes by cause for WAW and WMI'
AS
SELECT
  airport_icao,
  airport_iata AS warsaw_airport_iata,
  flight_year,
  flight_month,
  COALESCE(SUM(total_arrivals), 0) AS total_arrivals,
  COALESCE(SUM(delayed_arrivals), 0) AS delayed_arrivals,
  COALESCE(SUM(delayed_arrivals_15m), 0) AS delayed_arrivals_15m,
  ROUND(COALESCE(SUM(total_atfm_delay_min), 0), 2) AS total_atfm_delay_min,
  ROUND(COALESCE(SUM(total_weather_delay_min), 0), 2) AS total_weather_delay_min,
  ROUND(COALESCE(SUM(weather_delay_min), 0), 2) AS weather_delay_min,
  ROUND(COALESCE(SUM(deicing_weather_delay_min), 0), 2) AS deicing_weather_delay_min,
  ROUND(COALESCE(SUM(atc_capacity_delay_min), 0), 2) AS atc_capacity_delay_min,
  ROUND(COALESCE(SUM(atc_staffing_delay_min), 0), 2) AS atc_staffing_delay_min,
  ROUND(COALESCE(SUM(aerodrome_capacity_delay_min), 0), 2) AS aerodrome_capacity_delay_min,
  ROUND(COALESCE(SUM(equipment_delay_min), 0), 2) AS equipment_delay_min,
  ROUND(COALESCE(SUM(aerodrome_ground_delay_min), 0), 2) AS aerodrome_ground_delay_min,
  ROUND(COALESCE(SUM(non_weather_delay_min), 0), 2) AS non_weather_delay_min,
  CASE
    WHEN SUM(total_arrivals) > 0 THEN ROUND(COALESCE(SUM(total_atfm_delay_min), 0) / SUM(total_arrivals), 2)
    ELSE 0.0
  END AS avg_atfm_delay_per_arrival_min,
  CASE
    WHEN SUM(total_arrivals) > 0 THEN ROUND(100.0 * COALESCE(SUM(delayed_arrivals_15m), 0) / SUM(total_arrivals), 2)
    ELSE 0.0
  END AS atfm_delayed_15m_pct,
  CASE
    WHEN SUM(total_atfm_delay_min) > 0 THEN ROUND(100.0 * COALESCE(SUM(total_weather_delay_min), 0) / SUM(total_atfm_delay_min), 2)
    ELSE 0.0
  END AS weather_delay_share_pct
FROM workspace.silver.eurocontrol_delays_warsaw
GROUP BY airport_icao, airport_iata, flight_year, flight_month;
