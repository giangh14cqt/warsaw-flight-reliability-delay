-- Databricks Free Edition Bootstrap Script
-- Run this once in a Databricks SQL Editor or Notebook to initialize the
-- Medallion schemas and raw landing Unity Catalog Volume.
--
-- Note: In Databricks Free Edition, the default catalog is typically `workspace`.
-- If your team uses a different catalog name, update it below and in `.env`.

USE CATALOG workspace;

CREATE SCHEMA IF NOT EXISTS bronze
COMMENT 'Raw immutable landed data (OpenSky, Eurocontrol, METAR, Open-Meteo)';

CREATE SCHEMA IF NOT EXISTS silver
COMMENT 'Cleaned, deduplicated, UTC-normalized tables and flight-to-weather temporal joins';

CREATE SCHEMA IF NOT EXISTS gold
COMMENT 'Business-ready star schema and KPI aggregates for BI Dashboards and Genie';

CREATE VOLUME IF NOT EXISTS workspace.bronze.raw_landing
COMMENT 'Landing zone for raw downloaded Parquet/CSV/JSON files partitioned by source/year/month';

-- Verify setup
SHOW SCHEMAS IN workspace;
SHOW VOLUMES IN workspace.bronze;
