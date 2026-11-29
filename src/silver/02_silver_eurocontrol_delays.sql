-- Silver 2: EUROCONTROL Daily Airport Arrival ATFM Delays (EPWA & EPMO)
-- Ground-truth official delay minutes broken down by operational cause
-- (Weather vs. ATC Capacity vs. Staffing vs. Aerodrome vs. Equipment).

USE CATALOG workspace;
USE SCHEMA silver;

CREATE OR REPLACE TABLE workspace.silver.eurocontrol_delays_warsaw
CLUSTER BY (airport_icao, flight_date)
COMMENT 'Cleaned daily EUROCONTROL ATFM arrival delays by cause for EPWA (WAW) and EPMO (WMI)'
AS
WITH deduped AS (
  SELECT
    TRIM(APT_ICAO) AS airport_icao,
    CASE TRIM(APT_ICAO)
      WHEN 'EPWA' THEN 'WAW'
      WHEN 'EPMO' THEN 'WMI'
    END AS airport_iata,
    TRIM(APT_NAME) AS airport_name,
    CAST(TRY_TO_TIMESTAMP(TRIM(FLT_DATE)) AS DATE) AS flight_date,
    TRY_CAST(YEAR AS INT) AS flight_year,
    TRY_CAST(MONTH_NUM AS INT) AS flight_month,
    COALESCE(TRY_CAST(FLT_ARR_1 AS INT), 0) AS total_arrivals,
    COALESCE(TRY_CAST(DLY_APT_ARR_1 AS DOUBLE), 0.0) AS total_atfm_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_W_1 AS DOUBLE), 0.0) AS weather_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_D_1 AS DOUBLE), 0.0) AS deicing_weather_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_C_1 AS DOUBLE), 0.0) AS atc_capacity_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_S_1 AS DOUBLE), 0.0) AS atc_staffing_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_A_1 AS DOUBLE), 0.0) AS aerodrome_capacity_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_E_1 AS DOUBLE), 0.0) AS equipment_delay_min,
    COALESCE(TRY_CAST(DLY_APT_ARR_G_1 AS DOUBLE), 0.0) AS aerodrome_ground_delay_min,
    COALESCE(TRY_CAST(FLT_ARR_1_DLY AS INT), 0) AS delayed_arrivals,
    COALESCE(TRY_CAST(FLT_ARR_1_DLY_15 AS INT), 0) AS delayed_arrivals_15m,
    _ingested_at
  FROM workspace.bronze.eurocontrol_apt_dly
  WHERE TRIM(APT_ICAO) IN ('EPWA', 'EPMO')
    AND CAST(TRY_TO_TIMESTAMP(TRIM(FLT_DATE)) AS DATE) IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY TRIM(APT_ICAO), CAST(TRY_TO_TIMESTAMP(TRIM(FLT_DATE)) AS DATE)
    ORDER BY _ingested_at DESC
  ) = 1
)
SELECT
  airport_icao,
  airport_iata,
  airport_name,
  flight_date,
  flight_year,
  flight_month,
  total_arrivals,
  total_atfm_delay_min,
  (weather_delay_min + deicing_weather_delay_min) AS total_weather_delay_min,
  weather_delay_min,
  deicing_weather_delay_min,
  atc_capacity_delay_min,
  atc_staffing_delay_min,
  aerodrome_capacity_delay_min,
  equipment_delay_min,
  aerodrome_ground_delay_min,
  GREATEST(0.0, total_atfm_delay_min - (weather_delay_min + deicing_weather_delay_min)) AS non_weather_delay_min,
  delayed_arrivals,
  delayed_arrivals_15m,
  CASE
    WHEN total_arrivals > 0 THEN ROUND(total_atfm_delay_min / total_arrivals, 2)
    ELSE 0.0
  END AS avg_atfm_delay_per_arrival_min,
  CASE
    WHEN total_arrivals > 0 THEN ROUND(100.0 * delayed_arrivals_15m / total_arrivals, 2)
    ELSE 0.0
  END AS atfm_delayed_15m_pct,
  CASE
    WHEN total_atfm_delay_min > 0
      THEN ROUND(100.0 * (weather_delay_min + deicing_weather_delay_min) / total_atfm_delay_min, 2)
    ELSE 0.0
  END AS weather_delay_share_pct
FROM deduped;
