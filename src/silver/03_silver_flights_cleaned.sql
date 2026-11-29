-- Silver 3: Cleaned Warsaw Flights & Dual-Validation Delay Estimation (EPWA & EPMO)
--
-- Data Engineering Highlights:
--   1. Filters multi-million-row global OPDI Bronze table to Warsaw (EPWA / EPMO) ops.
--   2. Deduplicates by `id` (keeping latest ingestion).
--   3. Trims fixed-width callsign padding ('LOT335  ' -> 'LOT335') and resolves missing
--      `icao_operator` by extracting the 3-letter ICAO airline prefix from `callsign`.
--   4. Normalizes timestamps to UTC while deriving `Europe/Warsaw` local hour (DST-aware).
--   5. Filters corrupt durations (< 15 min or > 18 hours) and flags commercial vs. GA flights.
--   6. Estimates flight-level departure delay (`est_dep_delay_min`) for recurring scheduled
--      commercial callsigns using the monthly P20 local takeoff time as the on-time baseline,
--      plus `excess_flight_min` (actual airborne duration minus route median).

USE CATALOG workspace;
USE SCHEMA silver;

CREATE OR REPLACE TABLE workspace.silver.flights_cleaned
CLUSTER BY (warsaw_airport_icao, flight_date_utc)
COMMENT 'Cleaned, deduplicated Warsaw (EPWA/EPMO) flights with UTC/local timestamps and delay estimates'
AS
WITH warsaw_raw AS (
  SELECT
    id AS flight_id,
    LOWER(TRIM(icao24)) AS icao24,
    NULLIF(TRIM(flt_id), '') AS callsign,
    CAST(dof AS DATE) AS flight_date_utc,
    YEAR(dof) AS flight_year,
    MONTH(dof) AS flight_month,
    NULLIF(TRIM(adep), '') AS origin_icao,
    NULLIF(TRIM(ades), '') AS dest_icao,
    NULLIF(TRIM(registration), '') AS registration,
    NULLIF(TRIM(model), '') AS aircraft_model,
    NULLIF(TRIM(typecode), '') AS aircraft_typecode,
    NULLIF(TRIM(icao_aircraft_class), '') AS aircraft_class,
    NULLIF(TRIM(icao_operator), '') AS raw_operator_icao,
    first_seen AS first_seen_utc,
    last_seen AS last_seen_utc,
    _ingested_at
  FROM workspace.bronze.opdi_flights
  WHERE TRIM(adep) IN ('EPWA', 'EPMO')
     OR TRIM(ades) IN ('EPWA', 'EPMO')
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _ingested_at DESC) = 1
),
standardized AS (
  SELECT
    flight_id,
    icao24,
    callsign,
    flight_date_utc,
    flight_year,
    flight_month,
    origin_icao,
    dest_icao,
    -- Identify Warsaw airport and flight direction
    CASE
      WHEN origin_icao IN ('EPWA', 'EPMO') THEN origin_icao
      ELSE dest_icao
    END AS warsaw_airport_icao,
    CASE
      WHEN origin_icao = 'EPWA' OR (origin_icao NOT IN ('EPWA', 'EPMO') AND dest_icao = 'EPWA') THEN 'WAW'
      ELSE 'WMI'
    END AS warsaw_airport_iata,
    CASE
      WHEN origin_icao IN ('EPWA', 'EPMO') THEN 'DEPARTURE'
      ELSE 'ARRIVAL'
    END AS flight_direction,
    CASE
      WHEN origin_icao IN ('EPWA', 'EPMO') THEN dest_icao
      ELSE origin_icao
    END AS counterpart_icao,
    -- Entity resolution: fallback to 3-letter ICAO airline prefix from callsign when operator is NULL
    COALESCE(
      raw_operator_icao,
      NULLIF(REGEXP_EXTRACT(callsign, '^([A-Z]{3})[0-9]', 1), '')
    ) AS carrier_icao,
    -- Commercial scheduled flight heuristic: has both endpoints and standard 3-letter ICAO callsign
    (
      origin_icao IS NOT NULL
      AND dest_icao IS NOT NULL
      AND origin_icao <> dest_icao
      AND callsign RLIKE '^[A-Z]{3}[0-9]'
    ) AS is_commercial_flight,
    registration,
    aircraft_model,
    aircraft_typecode,
    aircraft_class,
    first_seen_utc,
    last_seen_utc,
    -- Event timestamp at Warsaw airport (takeoff for departures, landing for arrivals)
    CASE
      WHEN origin_icao IN ('EPWA', 'EPMO') THEN first_seen_utc
      ELSE last_seen_utc
    END AS warsaw_event_utc,
    ROUND((unix_timestamp(last_seen_utc) - unix_timestamp(first_seen_utc)) / 60.0, 2) AS actual_flight_duration_min
  FROM warsaw_raw
  WHERE first_seen_utc IS NOT NULL
    AND last_seen_utc IS NOT NULL
    AND last_seen_utc > first_seen_utc
),
valid_flights AS (
  SELECT
    *,
    from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw') AS warsaw_local_ts,
    HOUR(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw')) AS local_hour,
    MINUTE(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw')) AS local_minute,
    HOUR(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw')) * 60
      + MINUTE(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw')) AS local_min_of_day,
    DATE_FORMAT(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw'), 'E') AS day_of_week_name,
    DAYOFWEEK(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw')) AS day_of_week_num,
    DAYOFWEEK(from_utc_timestamp(warsaw_event_utc, 'Europe/Warsaw')) IN (1, 7) AS is_weekend
  FROM standardized
  -- Drop physically impossible durations (< 15 min transponder glitches or > 18h)
  WHERE actual_flight_duration_min BETWEEN 15.0 AND 1080.0
),
-- Compute monthly + day-of-week P20 takeoff/arrival baseline per recurring commercial callsign.
-- Grouping by day_of_week_num prevents low-cost carriers (e.g. Ryanair at WMI) that fly the
-- same callsign at different hours on different weekdays from creating false multi-hour delays.
-- Filtering IQR <= 90 min excludes unscheduled charters / rotating slots.
callsign_baselines AS (
  SELECT
    warsaw_airport_icao,
    flight_direction,
    counterpart_icao,
    callsign,
    flight_year,
    flight_month,
    day_of_week_num,
    COUNT(*) AS callsign_monthly_ops,
    PERCENTILE_APPROX(local_min_of_day, 0.20) AS baseline_p20_min_of_day
  FROM valid_flights
  WHERE is_commercial_flight
  GROUP BY
    warsaw_airport_icao,
    flight_direction,
    counterpart_icao,
    callsign,
    flight_year,
    flight_month,
    day_of_week_num
  HAVING COUNT(*) >= 3
     AND (PERCENTILE_APPROX(local_min_of_day, 0.75) - PERCENTILE_APPROX(local_min_of_day, 0.25)) <= 90
),
-- Compute median airborne flight duration per route (origin -> dest)
route_baselines AS (
  SELECT
    origin_icao,
    dest_icao,
    COUNT(*) AS route_ops_count,
    PERCENTILE_APPROX(actual_flight_duration_min, 0.50) AS route_median_duration_min
  FROM valid_flights
  WHERE origin_icao IS NOT NULL AND dest_icao IS NOT NULL
  GROUP BY origin_icao, dest_icao
  HAVING COUNT(*) >= 5
),
scored AS (
  SELECT
    f.*,
    cb.callsign_monthly_ops,
    cb.baseline_p20_min_of_day,
    -- Handle midnight wraparound cleanly; cap extreme outliers at +360 min
    CASE
      WHEN cb.baseline_p20_min_of_day IS NULL THEN NULL
      ELSE
        CASE
          WHEN (f.local_min_of_day - cb.baseline_p20_min_of_day) < -720
            THEN LEAST(360.0, GREATEST(0.0, (f.local_min_of_day - cb.baseline_p20_min_of_day) + 1440.0))
          WHEN (f.local_min_of_day - cb.baseline_p20_min_of_day) > 720
            THEN 0.0
          ELSE LEAST(360.0, GREATEST(0.0, f.local_min_of_day - cb.baseline_p20_min_of_day))
        END
    END AS est_delay_min,
    rb.route_median_duration_min,
    CASE
      WHEN rb.route_median_duration_min IS NOT NULL
        THEN ROUND(f.actual_flight_duration_min - rb.route_median_duration_min, 2)
      ELSE NULL
    END AS excess_flight_min
  FROM valid_flights f
  LEFT JOIN callsign_baselines cb
    ON f.warsaw_airport_icao = cb.warsaw_airport_icao
   AND f.flight_direction = cb.flight_direction
   AND f.counterpart_icao = cb.counterpart_icao
   AND f.callsign = cb.callsign
   AND f.flight_year = cb.flight_year
   AND f.flight_month = cb.flight_month
   AND f.day_of_week_num = cb.day_of_week_num
  LEFT JOIN route_baselines rb
    ON f.origin_icao = rb.origin_icao
   AND f.dest_icao = rb.dest_icao
)
SELECT
  flight_id,
  icao24,
  callsign,
  carrier_icao,
  is_commercial_flight,
  flight_date_utc,
  flight_year,
  flight_month,
  warsaw_airport_icao,
  warsaw_airport_iata,
  flight_direction,
  origin_icao,
  dest_icao,
  counterpart_icao,
  registration,
  aircraft_model,
  aircraft_typecode,
  aircraft_class,
  first_seen_utc,
  last_seen_utc,
  warsaw_event_utc,
  warsaw_local_ts,
  local_hour,
  day_of_week_name,
  day_of_week_num,
  is_weekend,
  actual_flight_duration_min,
  route_median_duration_min,
  excess_flight_min,
  callsign_monthly_ops,
  ROUND(est_delay_min, 1) AS est_delay_min,
  CASE WHEN est_delay_min IS NOT NULL THEN est_delay_min > 15.0 ELSE NULL END AS is_delayed_15m,
  CASE WHEN est_delay_min IS NOT NULL THEN est_delay_min > 60.0 ELSE NULL END AS is_severe_delay_60m
FROM scored;
