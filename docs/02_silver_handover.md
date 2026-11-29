# Silver Layer Handover Guide (Full 3-Year Dataset: 2023–2025)

> **Status:** Bronze & Silver layers are **100% complete, backfilled, and verified** on Databricks (`workspace.bronze.*` and `workspace.silver.*`) for **3 full calendar years (`2023-01-01` → `2025-12-31`)**.  
> **Handover Scope:** Ready for **Step 4 (Gold Layer, Data Quality & Semantic Layer)** and **Step 5 (BI Dashboard, Databricks Genie & Presentation)**.

---

## 1. Verified 3-Year Lakehouse Inventory

### Bronze Layer (`workspace.bronze.*`)
| Table | Date Range | Row Count | Notes |
|---|---|---:|---|
| `workspace.bronze.opdi_flights` | `2023-01-02` → `2025-12-31` | **46,416,928** | 36 monthly OPDI v002 Parquet files (~1.5 GB compressed) with schema-drift coalescing |
| `workspace.bronze.eurocontrol_apt_dly` | `2023-01-01` → `2025-12-31` | **302,010** | 3 yearly `apt_dly` CSVs (transcoded `latin-1` → `UTF-8`) |
| `workspace.bronze.weather_metar` | `2023-01-01` → `2025-12-31` | **105,174** | 30-minute IEM ASOS/METAR observations for `EPWA` & `EPMO` |

### Silver Layer (`workspace.silver.*`) — **Start Here for Gold!**
| Table | Date Range | Row Count | Grain / Primary Key |
|---|---|---:|---|
| **`workspace.silver.flights_with_weather`** *(Primary analytical table)* | `2023-01-02` → `2025-12-31` | **594,771** | 1 row per Warsaw (`EPWA`/`EPMO`) flight (`flight_id`) |
| `workspace.silver.flights_cleaned` | `2023-01-02` → `2025-12-31` | **594,771** | Cleaned flights before weather/Eurocontrol enrichment |
| `workspace.silver.weather_parsed` | `2023-01-01` → `2025-12-31` | **105,174** | 1 row per `(airport_icao, obs_utc_ts)` (30-min intervals) |
| `workspace.silver.eurocontrol_delays_warsaw` | `2023-01-01` → `2025-12-31` | **2,190** | 1 row per `(airport_icao, flight_date)` (1,095 days × 2 airports) |
| `workspace.silver.pipeline_quality_log` | Latest run | **1** | Bronze → Silver audit log & join match rates |

---

## 2. Key Columns in `workspace.silver.flights_with_weather`

Use `workspace.silver.flights_with_weather` as the single enriched source for all flight-level Gold tables:

* **Flight & Entity Keys:** `flight_id`, `icao24`, `callsign`, `carrier_icao`, `is_commercial_flight`, `warsaw_airport_icao` (`EPWA`/`EPMO`), `warsaw_airport_iata` (`WAW`/`WMI`), `flight_direction` (`DEPARTURE`/`ARRIVAL`), `origin_icao`, `dest_icao`, `counterpart_icao`, `aircraft_typecode`.
* **Time Dimensions (UTC + DST-aware `Europe/Warsaw`):** `flight_date_utc`, `flight_year`, `flight_month`, `warsaw_event_utc`, `warsaw_local_ts`, `local_hour` (0–23), `day_of_week_name`, `day_of_week_num`, `is_weekend`.
* **Delay & Performance Metrics:**
  * `est_delay_min` — Schedule-deviation delay (min) vs. monthly + day-of-week P20 baseline (`346,701` scored commercial flights).
  * `is_delayed_15m` — Boolean (`est_delay_min > 15.0`) → On-Time Performance (OTP) = `100 - AVG(is_delayed_15m) * 100`.
  * `is_severe_delay_60m` — Boolean (`est_delay_min > 60.0`).
  * `actual_flight_duration_min`, `route_median_duration_min`, `excess_flight_min` (airborne holding/rerouting proxy).
* **As-Of Runway Weather (`100.00%` match rate):** `metar_obs_utc_ts`, `weather_obs_lag_min`, `temp_c`, `visibility_km`, `wind_speed_kt`, `wind_gust_kt`, `precip_mm`, `is_fog`, `is_storm`, `is_freezing`, `is_high_wind`, `weather_severity_score` (`0` Clear → `3` Severe), `primary_weather_hazard` (`Clear`, `Fog`, `Snow/Ice`, `High Wind`, `Thunderstorm`, `Rain`).
* **Official Daily EUROCONTROL Context (`100.00%` match rate):** `daily_ec_arrivals`, `daily_ec_atfm_delay_min`, `daily_ec_weather_delay_min`, `daily_ec_non_weather_delay_min`, `daily_ec_atfm_delayed_15m_pct`, `daily_ec_weather_delay_share_pct`.

> **Tip for Gold Queries:** Filter `WHERE is_commercial_flight AND est_delay_min IS NOT NULL` when computing OTP, P90 delay, and airline/route reliability. Use `workspace.silver.eurocontrol_delays_warsaw` directly for daily airport-level official ATFM cause breakdowns (`weather_delay_min` vs. `atc_capacity_delay_min` vs. `atc_staffing_delay_min`).

---

## 3. Data Engineering Highlights (Ready for Presentation Slides!)

1. **46.4M-Row Parquet Schema Drift Rescued:** Starting in Sept 2025, EUROCONTROL switched `dof`/`first_seen`/`last_seen` from `TIMESTAMP_NTZ` to `TIMESTAMP` (and altered `id` integer width). Our Bronze loader coalesces `_rescued_data` so all 36 months load with **0 lost rows**.
2. **Non-UTF8 Encoding Fix:** EUROCONTROL `apt_dly_*.csv.bz2` uses `latin-1` (umlauts break UTF-8 parsers); ingestion transparently transcodes to UTF-8 without mutating values.
3. **30x+ Range-Join Optimization:** Naive 3-year as-of join between 595K flights and 105K METAR rows created ~31B candidate pairs (>5 min stall). Adding a **2-hour bucket Hash Equi-Join** (`FLOOR(unix_ts / 7200)`, offset `0..1`) cut execution time to **9.9 seconds** with **100.00% match coverage**.
4. **Low-Cost Carrier Schedule-Quirk Fix:** Ryanair (`WMI`) reuses callsigns at different hours on different weekdays; grouping baselines by `(callsign, day_of_week_num)` with `IQR <= 90m` eliminated false multi-hour delays.
5. **Initial 3-Year Signal Preview:**
   * **Snow/Ice** spikes >15m delay rates from **28.6% → 52.0%** at `WAW` and **29.6% → 56.2%** at `WMI`.
   * **Thunderstorms** hit `WMI` much harder (**56.8%** delayed, **42.5 min** avg, **103 min** P90) than `WAW` (**44.2%** delayed, **21.2 min** avg, **49 min** P90).

---

## 4. Teammate Next Steps (Gold, Semantic Layer, BI & Genie)

### Step A — Sync the Repo in Databricks Git Folders
1. Open your Git Folder in Databricks (`warsaw-flight-reliability-delay`) and click **Pull** on `main`.
2. *(Optional)* If working in a separate Databricks Free Edition workspace, run [notebooks/00_databricks_setup.sql](../notebooks/00_databricks_setup.sql), then [notebooks/01_bronze_ingestion_and_load.py](../notebooks/01_bronze_ingestion_and_load.py) (`DEV_MODE = false`), then [notebooks/02_silver_transformations.py](../notebooks/02_silver_transformations.py).

### Step B — Build Step 4: Gold Layer (`src/gold/`) & Semantic Layer (`semantic/`)
Create idempotent `CREATE OR REPLACE TABLE workspace.gold.*` SQL models covering the 4 core Gold tables from [project_idea_warsaw_flight_reliability_delay_radar.md](../project_idea_warsaw_flight_reliability_delay_radar.md):
1. `workspace.gold.route_reliability` — OTP, avg/median/P90 delay, severe delay (>60m) rate by `(warsaw_airport_iata, counterpart_icao, carrier_icao, flight_year, flight_month)`.
2. `workspace.gold.weather_delay_impact` — Delay stats by `(warsaw_airport_iata, primary_weather_hazard, weather_severity_score, flight_year)`.
3. `workspace.gold.hourly_risk_matrix` — Delay probability & avg/P90 delay by `(warsaw_airport_iata, day_of_week_num, day_of_week_name, local_hour)` to show evening cascading delays.
4. `workspace.gold.airport_benchmark` — Head-to-head `WAW` vs. `WMI` comparison for overlapping destinations (`counterpart_icao` served by both airports) + daily/monthly EUROCONTROL ATFM cause breakdown.
5. Document standardized KPIs and column glossaries in `semantic/` and add basic assertions (non-empty tables, OTP between 0–100%, no null keys) in `src/quality/`.

### Step C — Build Step 5: Consumption (BI Dashboard + Databricks Genie + Presentation)
1. **Databricks AI/BI Dashboard:** Connect directly to `workspace.gold.*` with 3 views: *Executive Overview (WAW vs. WMI)*, *Weather Impact Explorer*, and *Route & Time-of-Day Risk Planner*.
2. **Databricks Genie Space:** Attach the `workspace.gold.*` tables, paste the KPI definitions from `semantic/` into Genie's instructions, and test the 3 demo questions from `project_idea_warsaw_flight_reliability_delay_radar.md`.
3. **Presentation:** Combine the business insights (`WAW` vs. `WMI`, Snow/Ice & Thunderstorm vulnerability, evening cascade) with the engineering highlights in Section 3 above and a live Dashboard + Genie demo.
