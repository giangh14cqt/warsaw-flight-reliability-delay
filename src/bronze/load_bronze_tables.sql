-- Bronze Layer Delta Table Loaders (Idempotent)
-- Reads raw immutable files from /Volumes/workspace/bronze/raw_landing/ using
-- Databricks SQL `read_files()` and materializes Liquid-Clustered Delta tables.
--
-- Never mutates raw source values; only appends ingestion audit columns
-- (`_ingested_at`, `_source_file`) and derives partition/cluster helpers where needed.

USE CATALOG workspace;
USE SCHEMA bronze;

-- 1. OPDI v002 Flights (EUROCONTROL + OpenSky ADS-B)
CREATE OR REPLACE TABLE workspace.bronze.opdi_flights
CLUSTER BY (flight_year, flight_month, adep, ades)
COMMENT 'Raw immutable OPDI v002 monthly flight lists from EUROCONTROL/OpenSky'
AS
SELECT
  *,
  YEAR(dof) AS flight_year,
  MONTH(dof) AS flight_month,
  current_timestamp() AS _ingested_at,
  _metadata.file_path AS _source_file
FROM read_files(
  '/Volumes/workspace/bronze/raw_landing/opdi_flights/year=*/month=*/*.parquet',
  format => 'parquet'
);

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
