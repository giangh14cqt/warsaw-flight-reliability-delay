# Project Idea: Warsaw Flight Reliability & Delay Radar (WAW & WMI)

## 1. Problem Statement

Travelers flying through Warsaw's two airports—**Warsaw Chopin (`WAW` / `EPWA`)** and **Warsaw Modlin (`WMI` / `EPMO`)**—frequently face unpredictable delays, missed connections, and cancellations. While booking platforms display ticket prices and flight durations, they rarely expose **historical route reliability**, **airline punctuality**, or **weather vulnerability**.

**Goal:** Build a scalable, AI-assisted analytics platform that uncovers the true drivers of flight delays in and out of Warsaw—specifically quantifying the impact of **weather conditions**, **time of day**, **airline**, and **airport**—and lets users interactively assess flight risk before booking.

---

## 2. Core Business Questions

1. **Route & Airline Reliability:** Which routes and carriers operating out of `WAW` and `WMI` have the best and worst On-Time Performance (OTP)?
2. **Weather Impact Analysis:** How strongly do specific weather events (fog/low visibility, strong crosswinds, freezing rain/snow, thunderstorms) increase departure and arrival delays? Which airport (`WAW` vs. `WMI`) is more resilient to bad weather?
3. **Time-of-Day & Cascading Delays:** How much does delay risk increase from early morning departures to late evening flights due to knock-on aircraft rotation delays?
4. **Seasonal & Day-of-Week Patterns:** When are the highest-risk travel windows (e.g., winter fog season, summer storm peaks, Friday/Sunday congestion)?
5. **WAW vs. WMI Trade-off:** For overlapping destinations (e.g., London, Rome, Milan, Barcelona), how does punctuality compare between Chopin and Modlin?

---

## 3. Data Sources (Multi-GB Big Data Scope)

To meet the scalability and real-world engineering criteria, we combine three complementary datasets covering multiple years (e.g., 2–3+ years of historical operations):

### A. Flight Tracking Data — OpenSky Network
* **What it provides:** High-volume ADS-B flight tracking data (actual takeoff/landing timestamps, aircraft ICAO24 identifiers, callsigns, origin/destination airports, flight trajectories).
* **Scale:** Millions of rows / multi-GB time-series data (stored in compressed Parquet/CSV).
* **Value:** Captures *actual* operational behavior even when official airline reports are incomplete.

### B. Official Delay & Traffic Data — Eurocontrol (Aviation Intelligence / R&D Archive)
* **What it provides:** Scheduled vs. actual flight times, airport traffic volumes, and official ATFM (Air Traffic Flow Management) delay attributions (e.g., Weather vs. ATC Capacity vs. Staffing vs. Aerodrome).
* **Value:** Provides ground-truth delay labels and allows us to separate **weather-caused delays** from **airline/ATC operational delays**.

### C. Aviation & Historical Weather Data (Key Enrichment)
* **Primary Source – METAR Observations (NOAA ISD / Iowa Environmental Mesonet - IEM):**
  * Aviation-grade weather reports recorded every 30–60 minutes directly at airport runways for **`EPWA` (Chopin)** and **`EPMO` (Modlin)**.
  * **Key fields:** Temperature, dew point, wind speed & gusts, wind direction, visibility (km/m), cloud ceiling, precipitation, and raw METAR weather codes (`FG` fog, `TS` thunderstorm, `SN` snow, `FZRA` freezing rain).
* **Secondary Source – Open-Meteo Historical Weather API:**
  * Clean hourly weather fallback/enrichment for major destination airports (to detect when a Warsaw departure is delayed due to bad weather at the *destination*).

---

## 4. Real-World Data Engineering Challenges (For Presentation Highlights)

Rather than using a pre-cleaned dataset, our pipeline explicitly solves realistic big-data problems:
* **As-Of Temporal Joins at Scale:** Joining millions of flight events to the nearest preceding 30-minute METAR weather observation by `(airport_code, timestamp)`.
* **Identifier & Entity Resolution:** Mapping ICAO24 hex codes, airline callsigns, and mismatched airport codes (`WAW` $\leftrightarrow$ `EPWA`, `WMI` $\leftrightarrow$ `EPMO`).
* **Timezone & DST Normalization:** Converting all timestamps to UTC while preserving local `Europe/Warsaw` departure hours for business reporting (handling Daylight Saving Time transitions).
* **Messy Raw Data & Schema Drift:** Parsing semi-structured METAR strings, handling missing ADS-B signals/transponder dropouts, filtering diverted/aborted flights, and deduplicating overlapping ingestion batches.

---

## 5. Medallion Data Model

### Bronze Layer (Raw)
* `bronze_opensky_flights` — Raw flight records partitioned by `year`, `month`.
* `bronze_eurocontrol_delays` — Raw Eurocontrol delay & traffic extracts.
* `bronze_weather_metar` — Raw hourly/30-min METAR observations for `EPWA`, `EPMO`, and top destination airports.

### Silver Layer (Cleaned & Enriched)
* `silver_flights_cleaned` — Deduplicated flights filtered to Warsaw (`EPWA`/`EPMO`) arrivals & departures, normalized to UTC, with derived `delay_minutes`, `is_delayed_15m`, and `local_departure_hour`.
* `silver_weather_parsed` — Structured weather metrics (`visibility_km`, `wind_gust_kt`, `temp_c`, `precip_mm`) plus boolean hazard flags (`is_fog`, `is_storm`, `is_freezing`, `is_high_wind`) and a composite `weather_severity_score` (0–3).
* `silver_flights_with_weather` — Enriched flight-level table joined with origin/destination weather at scheduled and actual departure/arrival times.

### Gold Layer (Business Aggregates)
* `gold_route_reliability` — Aggregated OTP, average/median/P90 delay, and cancellation/severe-delay rates by `(airport, destination, airline, month)`.
* `gold_weather_delay_impact` — Delay statistics segmented by weather hazard type (`Clear`, `Fog`, `High Wind`, `Snow/Ice`, `Thunderstorm`) and airport (`WAW` vs. `WMI`).
* `gold_hourly_risk_matrix` — Delay probability by `(airport, day_of_week, local_hour)` to visualize cascading evening delays.
* `gold_airport_benchmark` — Head-to-head `WAW` vs. `WMI` performance comparison for shared routes.

---

## 6. Semantic Layer & Consumption (BI + AI)

### Semantic Layer (Context for Humans & AI)
Standardized business metric definitions documented in `/semantic/`:
* **On-Time Performance (OTP):** Percentage of flights departing/arriving with $\text{delay} \le 15\text{ minutes}$.
* **Severe Delay Rate:** Percentage of flights with $\text{delay} > 60\text{ minutes}$.
* **P90 Delay:** The 90th percentile delay in minutes (captures worst-case tail risk better than averages).
* **Weather-Adjusted Reliability:** Route punctuality isolated during clear weather vs. adverse weather conditions.

### Consumption 1: Interactive BI Dashboard
* **Executive Overview:** WAW vs. WMI reliability scorecards and monthly delay trends.
* **Weather Impact Explorer:** Interactive breakdown showing how fog, wind gusts, and winter conditions spike delays at each airport.
* **Route & Time Planner:** Filter by destination, airline, and departure hour to inspect historical delay distributions.

### Consumption 2: Conversational AI Travel Risk Assistant
An AI agent connected to the Gold/Semantic layer allowing users to ask natural-language questions such as:
* *"Which morning flight from Warsaw to London has the lowest delay risk in winter?"*
* *"How much more delayed is Modlin compared to Chopin during foggy weather?"*
* *"What are the top 5 most reliable airlines flying out of WAW after 6 PM?"*