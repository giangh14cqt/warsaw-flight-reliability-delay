-- Silver 1: Parsed & Standardized METAR Aviation Weather (EPWA & EPMO)
-- Handles IEM sentinel values ('M' = missing, 'T' = trace precipitation),
-- converts Imperial units (F, miles, inches) -> SI/Aviation units (C, km, mm, kt),
-- extracts aviation weather hazard flags from both `wxcodes` and raw `metar`,
-- and computes a composite `weather_severity_score` (0-3).

USE CATALOG workspace;
USE SCHEMA silver;

CREATE OR REPLACE TABLE workspace.silver.weather_parsed
CLUSTER BY (airport_icao, obs_utc_ts)
COMMENT 'Cleaned, deduplicated 30-minute METAR weather observations for EPWA (WAW) and EPMO (WMI)'
AS
WITH deduped AS (
  SELECT
    TRIM(station) AS airport_icao,
    TRY_TO_TIMESTAMP(TRIM(valid), 'yyyy-MM-dd HH:mm') AS obs_utc_ts,
    NULLIF(TRIM(tmpf), 'M') AS tmpf_raw,
    NULLIF(TRIM(dwpf), 'M') AS dwpf_raw,
    NULLIF(TRIM(relh), 'M') AS relh_raw,
    NULLIF(TRIM(drct), 'M') AS drct_raw,
    NULLIF(TRIM(sknt), 'M') AS sknt_raw,
    NULLIF(TRIM(gust), 'M') AS gust_raw,
    NULLIF(TRIM(vsby), 'M') AS vsby_raw,
    NULLIF(TRIM(p01i), 'M') AS p01i_raw,
    NULLIF(TRIM(alti), 'M') AS alti_raw,
    NULLIF(TRIM(wxcodes), 'M') AS wxcodes,
    TRIM(metar) AS raw_metar,
    _ingested_at
  FROM workspace.bronze.weather_metar
  WHERE TRIM(station) IN ('EPWA', 'EPMO')
    AND TRY_TO_TIMESTAMP(TRIM(valid), 'yyyy-MM-dd HH:mm') IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY TRIM(station), TRY_TO_TIMESTAMP(TRIM(valid), 'yyyy-MM-dd HH:mm')
    ORDER BY _ingested_at DESC
  ) = 1
),
parsed AS (
  SELECT
    airport_icao,
    CASE airport_icao
      WHEN 'EPWA' THEN 'WAW'
      WHEN 'EPMO' THEN 'WMI'
    END AS airport_iata,
    obs_utc_ts,
    from_utc_timestamp(obs_utc_ts, 'Europe/Warsaw') AS obs_local_ts,
    DATE(obs_utc_ts) AS obs_date_utc,
    YEAR(obs_utc_ts) AS obs_year,
    MONTH(obs_utc_ts) AS obs_month,
    -- Unit conversions (F -> C, statute miles -> km, inches -> mm; 'T' trace -> 0.1 mm)
    ROUND((TRY_CAST(tmpf_raw AS DOUBLE) - 32.0) * 5.0 / 9.0, 2) AS temp_c,
    ROUND((TRY_CAST(dwpf_raw AS DOUBLE) - 32.0) * 5.0 / 9.0, 2) AS dewpoint_c,
    ROUND(TRY_CAST(relh_raw AS DOUBLE), 1) AS rel_humidity_pct,
    TRY_CAST(drct_raw AS DOUBLE) AS wind_dir_deg,
    TRY_CAST(sknt_raw AS DOUBLE) AS wind_speed_kt,
    TRY_CAST(gust_raw AS DOUBLE) AS wind_gust_kt,
    CASE
      WHEN TRY_CAST(vsby_raw AS DOUBLE) IS NOT NULL
        THEN ROUND(TRY_CAST(vsby_raw AS DOUBLE) * 1.60934, 2)
      WHEN raw_metar RLIKE '\\b(CAVOK|9999)\\b'
        THEN 10.0
      ELSE NULL
    END AS visibility_km,
    CASE
      WHEN p01i_raw = 'T' THEN 0.1
      WHEN TRY_CAST(p01i_raw AS DOUBLE) IS NOT NULL
        THEN ROUND(TRY_CAST(p01i_raw AS DOUBLE) * 25.4, 2)
      ELSE 0.0
    END AS precip_mm,
    TRY_CAST(alti_raw AS DOUBLE) AS altimeter_inhg,
    wxcodes,
    raw_metar
  FROM deduped
),
flags AS (
  SELECT
    *,
    -- Aviation hazard boolean flags (checked against both wxcodes and raw METAR text)
    (
      COALESCE(wxcodes, '') RLIKE '(FG|BR|MIFG|FZFG)'
      OR COALESCE(raw_metar, '') RLIKE '\\b(FG|MIFG|FZFG|BCFG|PRFG)\\b'
      OR (visibility_km IS NOT NULL AND visibility_km < 1.5)
    ) AS is_fog,
    (
      COALESCE(wxcodes, '') RLIKE '(TS|SQ|GR|VCTS)'
      OR COALESCE(raw_metar, '') RLIKE '\\b([+-]?TS[A-Z]*|VCTS|SQ|GR)\\b'
    ) AS is_storm,
    (
      COALESCE(wxcodes, '') RLIKE '(FZ|SN|SG|IC|PL|BLSN)'
      OR COALESCE(raw_metar, '') RLIKE '\\b([+-]?(FZRA|FZDZ|SN|SG|PL|BLSN|RASN|SNRA))\\b'
      OR (temp_c IS NOT NULL AND temp_c <= 0.0 AND precip_mm > 0.0)
    ) AS is_freezing,
    (
      COALESCE(wind_speed_kt, 0.0) >= 20.0
      OR COALESCE(wind_gust_kt, 0.0) >= 28.0
    ) AS is_high_wind
  FROM parsed
)
SELECT
  *,
  -- Composite weather severity score: 0=Clear, 1=Marginal, 2=Adverse, 3=Severe
  CASE
    WHEN is_storm OR (is_freezing AND (is_fog OR is_high_wind))
      OR (visibility_km IS NOT NULL AND visibility_km < 0.8)
      OR COALESCE(wind_gust_kt, 0.0) >= 38.0
      THEN 3
    WHEN is_freezing OR is_fog OR is_high_wind
      THEN 2
    WHEN precip_mm >= 1.0
      OR (visibility_km IS NOT NULL AND visibility_km < 5.0)
      OR COALESCE(wind_speed_kt, 0.0) >= 14.0
      THEN 1
    ELSE 0
  END AS weather_severity_score,
  -- Primary categorical weather hazard (mutually exclusive, ordered by operational risk)
  CASE
    WHEN is_storm THEN 'Thunderstorm'
    WHEN is_freezing THEN 'Snow/Ice'
    WHEN is_fog THEN 'Fog'
    WHEN is_high_wind THEN 'High Wind'
    WHEN precip_mm >= 1.0 THEN 'Rain'
    ELSE 'Clear'
  END AS primary_weather_hazard
FROM flags;
