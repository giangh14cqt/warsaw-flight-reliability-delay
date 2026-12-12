-- source is the flight table, so questions can mix hour + route + airline
-- dashboard still uses the aggregated gold tables

CREATE SCHEMA IF NOT EXISTS workspace.gold;

CREATE OR REPLACE VIEW workspace.gold.flight_metrics
WITH METRICS
LANGUAGE YAML
AS $$
version: 0.1
source: |
  SELECT
    warsaw_airport_iata,
    CASE warsaw_airport_iata
      WHEN 'WAW' THEN 'Warsaw Chopin'
      WHEN 'WMI' THEN 'Warsaw Modlin'
    END AS airport_name,
    flight_direction,
    counterpart_icao,
    carrier_icao,
    flight_year,
    flight_month,
    CASE
      WHEN flight_month IN (12, 1, 2) THEN 'winter'
      WHEN flight_month IN (3, 4, 5) THEN 'spring'
      WHEN flight_month IN (6, 7, 8) THEN 'summer'
      ELSE 'autumn'
    END AS season,
    local_hour,
    CASE
      WHEN local_hour BETWEEN 5 AND 11 THEN 'morning'
      WHEN local_hour BETWEEN 12 AND 17 THEN 'afternoon'
      WHEN local_hour >= 18 THEN 'evening'
      ELSE 'night'
    END AS time_of_day,
    day_of_week_name,
    primary_weather_hazard,
    weather_severity_score,
    CASE
      WHEN counterpart_icao IN ('EGLL', 'EGKK', 'EGSS', 'EGGW', 'EGLC') THEN 'London'
      WHEN counterpart_icao IN ('LIRF', 'LIRA') THEN 'Rome'
      WHEN counterpart_icao IN ('LIMC', 'LIML', 'LIME') THEN 'Milan'
      WHEN counterpart_icao = 'LEBL' THEN 'Barcelona'
    END AS city_name,
    is_delayed_15m,
    is_severe_delay_60m,
    est_delay_min
  FROM workspace.silver.flights_with_weather
  WHERE is_commercial_flight = TRUE
    AND est_delay_min IS NOT NULL
    AND counterpart_icao IS NOT NULL
    AND carrier_icao IS NOT NULL
dimensions:
  - name: Airport
    expr: warsaw_airport_iata
  - name: Airport name
    expr: airport_name
  - name: Direction
    expr: flight_direction
  - name: Destination airport
    expr: counterpart_icao
  - name: Airline
    expr: carrier_icao
  - name: Year
    expr: flight_year
  - name: Month
    expr: flight_month
  - name: Season
    expr: season
  - name: Local hour
    expr: local_hour
  - name: Time of day
    expr: time_of_day
  - name: Weekday
    expr: day_of_week_name
  - name: Weather
    expr: primary_weather_hazard
  - name: Weather severity
    expr: weather_severity_score
  - name: City
    expr: city_name
measures:
  - name: Flights
    expr: COUNT(1)
  - name: OTP pct
    expr: 100.0 - 100.0 * SUM(CASE WHEN is_delayed_15m THEN 1 ELSE 0 END) / NULLIF(COUNT(1), 0)
  - name: Delay over 15m pct
    expr: 100.0 * SUM(CASE WHEN is_delayed_15m THEN 1 ELSE 0 END) / NULLIF(COUNT(1), 0)
  - name: Severe delay pct
    expr: 100.0 * SUM(CASE WHEN is_severe_delay_60m THEN 1 ELSE 0 END) / NULLIF(COUNT(1), 0)
  - name: Avg delay min
    expr: SUM(est_delay_min) / NULLIF(COUNT(1), 0)
$$;
