# KPIs

OTP is the share of commercial flights with `est_delay_min` <= 15. In silver, `is_delayed_15m` is `est_delay_min > 15`, so a delay of exactly 15 minutes still counts as on time.

`est_delay_min` is our estimate from OPDI (how late the flight was vs the usual time for that callsign). It is not the official Eurocontrol number. Official delay minutes by cause are in `airport_atfm_causes_monthly`.

On one gold row, `otp_pct` = `100 - avg(is_delayed_15m) * 100`. Same thing as `100.0 - 100.0 * delayed_15m_count / flight_count`.

If a query adds several gold rows together, do not `avg(otp_pct)` or `avg(delay_15m_rate_pct)` or `avg(avg_delay_min)`. A row with 40 flights would count the same as a row with 4000. Recalculate:

```sql
100.0 * SUM(delayed_15m_count) / SUM(flight_count)
100.0 - 100.0 * SUM(delayed_15m_count) / SUM(flight_count)
SUM(total_delay_min) / SUM(flight_count)
```

The first line is the delay rate, the second is OTP, the third is the average delay in minutes. If a chart rolls gold rows up further (for example year and severity into one weather type), do not filter `is_reliable_sample` before the `GROUP BY`. Use `HAVING SUM(flight_count) >= 30` after it.

`weather_delay_share_pct` is already on a 0-100 scale: `100 * total_weather_delay_min / total_atfm_delay_min`.

In the gold tables, `is_reliable_sample` means `flight_count >= 30`. In `flight_metrics` (Genie) that column does not exist. Filter to `Flights >= 30` before ranking a route, destination or airline.

WAW is Warsaw Chopin (EPWA). WMI is Warsaw Modlin (EPMO). Genie should filter Airport = 'WAW' or Airport name = 'Warsaw Chopin', not Airport = 'Chopin' or 'Modlin' alone.

`flight_direction` is `DEPARTURE` or `ARRIVAL`. "Out of WAW" means Airport = WAW and Direction = DEPARTURE.

`primary_weather_hazard` values from silver are exactly: Clear, Fog, Snow/Ice, High Wind, Thunderstorm, Rain. Unknown only if a flight has no METAR. Fog is the word Fog, not FOG.

`day_of_week_name` comes from `date_format(..., 'E')` in silver, so the values are short names: Mon, Tue, Wed, Thu, Fri, Sat, Sun. Not "Friday". Worth a quick `SELECT DISTINCT day_of_week_name` in case the cluster locale is not English.

`hourly_risk_matrix` has no `flight_year`. The hours are pooled across 2023-2025 so the cells are not tiny. Don't put a year filter on that chart.

Winter = months 12, 1, 2. Morning = local hour 5 to 11. After 6pm = local hour >= 18.

City names are not in the raw data, only ICAO codes. For the demo questions:

- London: EGLL, EGKK, EGSS, EGGW, EGLC
- Rome: LIRF, LIRA
- Milan: LIMC, LIML, LIME (Bergamo)
- Barcelona: LEBL

Genie should use `workspace.gold.flight_metrics` for flight questions. That view is built on the flight table, so it can filter hour, route and airline at the same time. Definitions sit in the view (same idea as class 5), not only in this file.

Use `airport_atfm_causes_monthly` only for official ATFM causes. Don't join it to the flight metrics. The other gold tables are for the dashboard.
