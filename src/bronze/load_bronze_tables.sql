-- Bronze Layer Delta Table Loaders (Idempotent)
-- Reads raw immutable files from /Volumes/workspace/bronze/raw_landing/ using
-- Databricks SQL `read_files()` and materializes Liquid-Clustered Delta tables.
--
-- Never mutates raw source values; only appends ingestion audit columns
-- (`_ingested_at`, `_source_file`) and derives partition/cluster helpers where needed.

USE CATALOG workspace;
USE SCHEMA bronze;

-- 1. OPDI v002 Flights (EUROCONTROL + OpenSky ADS-B)
-- Real-world Schema Drift Handling:
--   * Between 2023-01..2025-08 and 2025-09..2025-12, EUROCONTROL changed `dof`,
--     `first_seen`, and `last_seen` from TIMESTAMP_NTZ to TIMESTAMP (UTC), and some
--     2025 files changed `id` integer width. Databricks `read_files()` safely captures
--     mismatched fields in `_rescued_data`; we coalesce them here so all 36 months
--     (46M+ rows) are uniformly typed while preserving `_rescued_data` for auditability.
CREATE OR REPLACE TABLE workspace.bronze.opdi_flights
CLUSTER BY (flight_year, flight_month, adep, ades)
COMMENT 'Raw OPDI v002 monthly flight lists from EUROCONTROL/OpenSky with schema-drift coalescing'
AS
WITH raw_opdi AS (
  SELECT
    *,
    _metadata.file_path AS _source_file
  FROM read_files(
    '/Volumes/workspace/bronze/raw_landing/opdi_flights/year=*/month=*/*.parquet',
    format => 'parquet'
  )
)
SELECT
  COALESCE(CAST(id AS STRING), get_json_object(_rescued_data, '$.id')) AS id,
  icao24,
  flt_id,
  COALESCE(dof, TRY_TO_TIMESTAMP(get_json_object(_rescued_data, '$.dof'))) AS dof,
  adep,
  ades,
  adep_p,
  ades_p,
  registration,
  model,
  typecode,
  icao_aircraft_class,
  icao_operator,
  COALESCE(first_seen, TRY_TO_TIMESTAMP(get_json_object(_rescued_data, '$.first_seen'))) AS first_seen,
  COALESCE(last_seen, TRY_TO_TIMESTAMP(get_json_object(_rescued_data, '$.last_seen'))) AS last_seen,
  version,
  unix_time,
  YEAR(COALESCE(dof, TRY_TO_TIMESTAMP(get_json_object(_rescued_data, '$.dof')))) AS flight_year,
  MONTH(COALESCE(dof, TRY_TO_TIMESTAMP(get_json_object(_rescued_data, '$.dof')))) AS flight_month,
  _rescued_data,
  current_timestamp() AS _ingested_at,
  _source_file
FROM raw_opdi;

-- 2. EUROCONTROL Airport Arrival ATFM Delays (apt_dly)
CREATE OR REPLACE TABLE workspace.bronze.eurocontrol_apt_dly
CLUSTER BY (YEAR, APT_ICAO)
COMMENT 'Raw immutable EUROCONTROL daily Airport Arrival ATFM Delays by cause (UTF-8 transcoded)'
AS
SELECT
  *,
  current_timestamp() AS _ingested_at,
  _metadata.file_path AS _source_file
FROM read_files(
  '/Volumes/workspace/bronze/raw_landing/eurocontrol_apt_dly/year=*/*.csv',
  format => 'csv',
  header => true,
  inferSchema => false
);

-- 3. IEM ASOS/METAR 30-Minute Aviation Weather Observations (EPWA & EPMO)
CREATE OR REPLACE TABLE workspace.bronze.weather_metar
CLUSTER BY (station, valid)
COMMENT 'Raw immutable IEM METAR/ASOS 30-minute runway weather reports for EPWA and EPMO'
AS
SELECT
  *,
  current_timestamp() AS _ingested_at,
  _metadata.file_path AS _source_file
FROM read_files(
  '/Volumes/workspace/bronze/raw_landing/weather_metar/year=*/*.csv',
  format => 'csv',
  header => true,
  inferSchema => false
);
