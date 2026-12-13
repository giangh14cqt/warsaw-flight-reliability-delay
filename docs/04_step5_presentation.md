# Presentation runbook — Warsaw Flight Reliability Radar

## Asset links (Full 3-Year `2023–2025` Live Workspace)

- [Published AI/BI Dashboard](https://dbc-70a08e31-3e0a.cloud.databricks.com/dashboardsv3/01f1f710cc511b2c8e3b91af333b6c3a/published?o=7474654479705134)
- [Databricks Genie space](https://dbc-70a08e31-3e0a.cloud.databricks.com/genie/rooms/01f1f710cdb51d2d9e43d3a7d52c40d3?o=7474654479705134)
- Slide deck: `docs/Warsaw_Flight_Reliability_Radar.pptx`

## 7-minute presentation flow

1. **Problem (40 sec):** Booking sites show price and duration but not historical reliability, weather vulnerability, or late-evening operational risk for WAW and WMI.
2. **Architecture (50 sec):** Public OPDI, Eurocontrol and METAR data flow through Bronze, Silver and Gold Delta tables into an AI/BI Dashboard and Genie.
3. **Scale (40 sec):** The verified full run processed 46.4M Bronze flight rows into 594,771 Warsaw flight records enriched with 105,174 METAR observations.
4. **Engineering (70 sec):** Mention schema drift rescue, Latin-1 transcoding, UTC/Warsaw DST handling, and the 2-hour bucket as-of join that reduced a ~31B-row candidate join to 9.9 seconds.
5. **Insights (60 sec):** In the verified full run, Snow/Ice increased the >15-minute delay rate from 28.6% to 52.0% at WAW and from 29.6% to 56.2% at WMI. Thunderstorms affected WMI more strongly than WAW.
6. **Dashboard demo (70 sec):** Show Executive Overview, Weather Impact Explorer, then Route & Time-of-Day Risk Planner.
7. **Genie demo (70 sec):** Ask one prepared question. Use the after-6-PM airline question for the sample workspace; winter and fog questions need the full backfill.
8. **Limitations and close (40 sec):** `est_delay_min` is a callsign schedule-deviation proxy, not an official scheduled delay. Official ATFM causes remain in a separate table.

## Live demo script

### Dashboard

1. Open **Executive Overview** and explain the four departure KPIs.
2. Point out that the WAW/WMI OTP chart is weighted by flight counts.
3. Explain that the ATFM chart is official Eurocontrol airport-level data and is intentionally separate from the OPDI proxy.
4. Open **Weather Impact Explorer** and compare the same hazard across WAW and WMI.
5. Open **Route & Time-of-Day Risk Planner** and show how delay risk changes by local departure hour.

### Genie

Ask:

> What are the top 5 most reliable airlines flying out of WAW after 6 PM?

Expected behavior:

- filters `Airport = WAW`, `Direction = DEPARTURE`, and `Local hour >= 18`;
- groups by airline;
- requires at least 30 flights;
- returns flight count, OTP and average delay.

In the current sample test, Genie returned LOT, WZZ and RYR and completed the generated SQL successfully. Treat this as a functional demo, not a three-year business conclusion.

## Methodology guardrails

- OTP means `est_delay_min <= 15` for commercial flights.
- `est_delay_min` is estimated relative to the usual callsign time.
- Rankings require at least 30 flights.
- Do not average precomputed percentages; recompute them from counts.
- Do not join official ATFM airport-month totals to flight-level metrics.
- Production workspace (`uw-bigdata`): full 3-year `2023–2025` backfill verified across Bronze, Silver, Gold (`overall_status = PASS`), Metric View, AI/BI Dashboard, and Genie Space.
