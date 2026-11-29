# Step 1: Data Discovery & Overlap Audit

> **Date:** 2026-11-29  
> **Scope:** Live endpoint verification, schema inspection, date overlap, and join/delay strategy for **Warsaw Chopin (`EPWA` / `WAW`)** and **Warsaw Modlin (`EPMO` / `WMI`)**.

---

## 1. Verified Data Sources & Live Endpoints

All four sources are **public, free, require zero API keys**, and support reproducible, idempotent batch downloads directly into Databricks Unity Catalog Volumes (`/Volumes/workspace/bronze/raw_landing`).

| # | Source | Live Endpoint Pattern | Format | Verified Coverage | Scale (3-Year Scope: 2023–2025) |
|---|---|---|---|---|---|
| 1 | **OPDI v002 Flight List** *(EUROCONTROL PRU + OpenSky Network)* | `https://www.eurocontrol.int/performance/data/download/OPDI/v002/flight_list/flight_list_{YYYYMM}.parquet` | Apache Parquet (monthly) | `2022-01` → `2026-09` (HTTP 200) | ~35–52 MB/month → **~1.5–2.0 GB compressed Parquet** (~50M+ global rows; ~450K+ Warsaw rows) |
| 2 | **EUROCONTROL Airport Arrival ATFM Delays (`apt_dly`)** | `https://www.eurocontrol.int/performance/data/download/csv/apt_dly_{YYYY}.csv.bz2` | Bzip2 CSV (yearly) | `2022` → `2026` (HTTP 200) | ~500 KB/year (~101K rows/yr across EU airports; 365 rows/yr each for `EPWA` & `EPMO`) |
| 3 | **IEM ASOS/METAR Observations** *(Iowa Environmental Mesonet)* | `https://mesonet.agron.iastate.edu/cgi-bin/request/asos.py?station=EPWA&station=EPMO&data=all&...&tz=Etc%2FUTC&format=onlycomma` | CSV (30-min intervals) | Multi-decade → present (HTTP 200) | ~35K rows/year (~105K rows for 3 years; 48 obs/day per airport) |
| 4 | **Open-Meteo Historical Archive** *(Destination weather enrichment)* | `https://archive-api.open-meteo.com/v1/archive?latitude={lat}&longitude={lon}&start_date=...&hourly=...&timezone=UTC` | JSON (hourly) | Multi-decade → present (HTTP 200) | On-demand for top Warsaw destination airports |

---

## 2. Recommended Historical Scope

* **Target Date Range:** **`2023-01-01` to `2025-12-31` (3 full calendar years = 36 months)**
  * Covers 3 full winter fog/snow seasons and 3 full summer thunderstorm/peak-travel seasons.
  * 100% overlap across all 4 data sources.
  * Meets the **Multi-GB Big Data** scalability criterion (~1.5–2.0 GB compressed / ~6+ GB uncompressed Parquet in Bronze before filtering/enrichment in Spark).
* **Sample / Dev Window (`DEV_MODE=true`):** `2025-06-01` to `2025-06-07` (saved in `data/sample/`).

---

## 3. Real-World Data Quality Issues Discovered (Presentation Highlights)

Even in our initial 7-day / 1-month probe, we identified 6 realistic data engineering issues to handle explicitly in the Silver layer:

1. **Non-UTF8 Encoding in Eurocontrol CSVs:** `apt_dly_2025.csv.bz2` uses `latin-1` (`cp1252`) encoding (fails UTF-8 decoding on European airport names containing umlauts like `ü`).
2. **Trailing Whitespace in Callsigns:** OPDI `flt_id` values contain fixed-width trailing spaces (e.g., `'LOT335  '`, `'RYR4FJ  '`) requiring `TRIM()`.
3. **Missing Operator Codes:** `icao_operator` is frequently `NULL` even when `flt_id` clearly identifies the carrier (`LOT*`, `RYR*`, `WZZ*`). Silver will coalesce `icao_operator` with the 3-letter ICAO prefix of `flt_id`.
4. **Empty Strings vs. NULLs:** `adep_p` / `ades_p` use `''` instead of `NULL`, and general aviation / private registrations (e.g., `SPTIR`) appear with `ades = NULL`.
5. **METAR Sentinel Values:** IEM METAR uses `'M'` for missing numerics (`gust`, `drct`, `vsby`) and `'T'` for trace precipitation (`p01i`), requiring safe casting and regex parsing of `wxcodes` / raw `metar` strings (`MIFG`, `FG`, `TS`, `SN`, `FZRA`).
6. **Timezone & DST Handling:** OPDI (`first_seen`, `last_seen`) and IEM METAR (`valid`) are in **UTC**; Silver must preserve UTC for joins while deriving `Europe/Warsaw` local departure hour (handling CET/CEST DST transitions).

---

## 4. Dual-Validation Delay & Join Strategy

Because OpenSky/OPDI ADS-B tracks capture **actual** `first_seen` / `last_seen` timestamps rather than airline-published schedules, we use a **dual-validation methodology**:

1. **Official Ground-Truth Airport Delays (EUROCONTROL `apt_dly`):**
   * Exact daily ATFM arrival delay minutes for `EPWA` and `EPMO`, broken down by official cause: **Weather (`DLY_APT_ARR_W_1`)**, ATC Capacity (`C`), Staffing (`S`), Aerodrome (`A`), Equipment (`E`), plus `FLT_ARR_1_DLY` and `FLT_ARR_1_DLY_15`.
2. **Flight-Level Delay Estimation & Airborne Excess Time (OPDI `flight_list`):**
   * **Estimated Departure Delay (`est_dep_delay_min`):** For recurring commercial callsigns (`(adep, ades, flt_id, year, month)` with `n >= 8` flights), use the **20th percentile (P20)** departure time-of-day as the on-time baseline; `actual - baseline` accurately tracks departure delays and cascading evening delays (verified IQR of 8–16 min for regular routes like `LOT7VR`, `WZZ6834`, `LOT1VZ`).
   * **Excess Airborne Duration (`excess_flight_min`):** Actual flight duration minus clear-weather median duration for `(adep, ades)`.
   * **Cross-Validation:** Correlate OPDI flight-level weather delay spikes against EUROCONTROL's official daily `DLY_APT_ARR_W_1` weather delay minutes.
3. **As-Of Temporal Join (Flights $\bowtie$ Weather):**
   * Join each Warsaw flight `(airport_icao, event_utc_ts)` to the **latest preceding 30-minute METAR observation** (`metar_ts <= event_utc_ts` within a 90-minute lookback window) using Spark window/range join.
