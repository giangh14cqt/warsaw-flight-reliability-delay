# Gold handover

Silver has to exist first (`notebooks/02_silver_transformations.py`). Then run `notebooks/03_gold_aggregations.py`. At the end `workspace.gold.pipeline_quality_log.overall_status` should be PASS. The notebook fails the cell if it is not.

## Tables

- `workspace.gold.route_reliability` - airport, direction, route, airline, year, month
- `workspace.gold.weather_delay_impact` - airport, direction, weather, severity, year
- `workspace.gold.hourly_risk_matrix` - airport, direction, weekday, local hour. No year column.
- `workspace.gold.airport_benchmark` - WAW vs WMI only where both airports have >= 30 flights on that destination, year and direction
- `workspace.gold.airport_atfm_causes_monthly` - official Eurocontrol minutes by month. Different grain, don't mix it into the tables above.
- `workspace.gold.flight_metrics` - metric view for Genie, on top of `silver.flights_with_weather`

WAW is Warsaw Chopin (EPWA). WMI is Warsaw Modlin (EPMO). Weather values are Clear, Fog, Snow/Ice, High Wind, Thunderstorm, Rain.

`flight_direction` is DEPARTURE or ARRIVAL. Rankings for the demo should filter DEPARTURE when the question is about flights out of Warsaw.

`day_of_week_name` is Mon/Tue/Wed/Thu/Fri/Sat/Sun (silver uses date format `E`).

Each OPDI table has `flight_count`, `delayed_15m_count`, `severe_delay_60m_count`, `total_delay_min`. The `*_pct` and `avg_delay_min` columns are already aggregated. When a chart rolls rows up, weight them:

```sql
SELECT
  warsaw_airport_iata,
  primary_weather_hazard,
  SUM(flight_count) AS flight_count,
  ROUND(100.0 * SUM(delayed_15m_count) / SUM(flight_count), 1) AS delay_15m_rate_pct
FROM workspace.gold.weather_delay_impact
WHERE flight_direction = 'DEPARTURE'
GROUP BY warsaw_airport_iata, primary_weather_hazard
HAVING SUM(flight_count) >= 30
ORDER BY warsaw_airport_iata, delay_15m_rate_pct DESC;
```

`is_reliable_sample` is only for a chart that reads the rows as they are. The weather table is also split by year and severity, so filtering that flag before this `GROUP BY` would drop a hazard that is big enough only after the years are added together.

Friday heatmap (no year filter on this table):

```sql
SELECT local_hour, warsaw_airport_iata, delay_15m_rate_pct, flight_count
FROM workspace.gold.hourly_risk_matrix
WHERE day_of_week_name = 'Fri'
  AND flight_direction = 'DEPARTURE'
  AND is_reliable_sample
ORDER BY warsaw_airport_iata, local_hour;
```

## For the dashboard

1. WAW vs WMI - `airport_benchmark` and `airport_atfm_causes_monthly`
2. Weather - `weather_delay_impact`
3. Route and time of day - `route_reliability` and `hourly_risk_matrix`

On a chart that does not roll rows up, filter `is_reliable_sample`. If the chart groups further, use `HAVING SUM(flight_count) >= 30`. KPI text is in `semantic/kpi_glossary.md`.

## For Genie

Add `workspace.gold.flight_metrics` and `workspace.gold.airport_atfm_causes_monthly`.

The aggregated tables alone can't answer "London + morning + winter" or "airlines out of WAW after 6pm", because no single gold table has route, hour and airline together. The metric view can, because it reads flights directly. Don't also point Genie at every gold aggregate or it will average the percentages.

Paste the short rules from `semantic/kpi_glossary.md` (London ICAO codes, winter, morning, don't mix ATFM with OPDI).

Demo questions:

1. Morning flights from Warsaw to London with the lowest delay risk in winter.
2. Modlin vs Chopin in fog.
3. Top 5 airlines out of WAW after 6pm.
