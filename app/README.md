# Step 5: AI/BI Dashboard and Genie

## Deployed assets

- **AI/BI Dashboard:** `Warsaw Flight Reliability Radar`
  - Dashboard ID: `01f1f6889044112fb0c133201b9a7430`
  - Pages: Executive Overview, Weather Impact Explorer, Route & Time-of-Day Risk Planner
  - [Open the published dashboard](https://dbc-30791e00-4bf1.cloud.databricks.com/dashboardsv3/01f1f6889044112fb0c133201b9a7430/published?o=7474656520856203)
- **Genie:** `Warsaw Flight Reliability Assistant`
  - Space ID: `01f1f6889a3419f4a4932e2df1b79237`
  - [Open the Genie space](https://dbc-30791e00-4bf1.cloud.databricks.com/genie/rooms/01f1f6889a3419f4a4932e2df1b79237?o=7474656520856203)

The dashboard uses the aggregated `workspace.gold.*` tables. Genie uses only:

- `workspace.gold.flight_metrics` for flight questions;
- `workspace.gold.airport_atfm_causes_monthly` for official Eurocontrol causes.

Keeping these sources separate prevents Genie from mixing the flight proxy with official airport-level ATFM delay minutes.

## Re-deploy

The deployment is idempotent: it validates every dashboard query, updates existing assets with the same names, and republishes the dashboard.

```powershell
python app/deploy_step5.py --profile uw-bigdata --warehouse-id 2e0bfcad4a6ad0e6
```

## Demo questions

1. Which morning flights from Warsaw to London have the lowest delay risk in winter?
2. How does Modlin compare with Chopin during fog?
3. What are the top 5 most reliable airlines flying out of WAW after 6 PM?

The third question was verified end-to-end in the sample workspace. Genie generated the intended metric-view SQL and returned three airlines with at least 30 flights.

## Data scope warning

The current Paweł workspace contains the June 2025 OPDI/METAR sample and the 2025 Eurocontrol file. The dashboard layout and Genie configuration are complete, but winter and three-year comparisons need the full `2023-2025` backfill described in `docs/02_silver_handover.md`.
