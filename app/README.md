# Step 5: AI/BI Dashboard and Genie

## Deployed assets (Full 3-Year `2023–2025` Production Workspace)

- **AI/BI Dashboard:** `Warsaw Flight Reliability Radar`
  - Dashboard ID: `01f1f710cc511b2c8e3b91af333b6c3a`
  - Pages: Executive Overview, Weather Impact Explorer, Route & Time-of-Day Risk Planner
  - [Open the published dashboard](https://dbc-70a08e31-3e0a.cloud.databricks.com/dashboardsv3/01f1f710cc511b2c8e3b91af333b6c3a/published?o=7474654479705134)
- **Genie:** `Warsaw Flight Reliability Assistant`
  - Space ID: `01f1f710cdb51d2d9e43d3a7d52c40d3`
  - [Open the Genie space](https://dbc-70a08e31-3e0a.cloud.databricks.com/genie/rooms/01f1f710cdb51d2d9e43d3a7d52c40d3?o=7474654479705134)

The dashboard uses the aggregated `workspace.gold.*` tables. Genie uses only:

- `workspace.gold.flight_metrics` for flight questions;
- `workspace.gold.airport_atfm_causes_monthly` for official Eurocontrol causes.

Keeping these sources separate prevents Genie from mixing the flight proxy with official airport-level ATFM delay minutes.

## Re-deploy

The deployment is idempotent: it validates every dashboard query, updates existing assets with the same names, and republishes the dashboard.

```bash
python3 app/deploy_step5.py --profile uw-bigdata --warehouse-id 7c2cd7d373bdc8c0
```

## Demo questions

1. Which morning flights from Warsaw to London have the lowest delay risk in winter?
2. How does Modlin compare with Chopin during fog?
3. What are the top 5 most reliable airlines flying out of WAW after 6 PM?

## Verified data scope

All 5 Gold tables (`workspace.gold.*`), the `workspace.gold.flight_metrics` Metric View, and `workspace.gold.pipeline_quality_log` (`overall_status = PASS`) are populated with the full **3-year (`2023–2025`) dataset** (319,318 scored WAW flights + 27,383 scored WMI flights; 72 monthly EUROCONTROL ATFM records), so all three demo questions work live including winter and fog comparisons.
