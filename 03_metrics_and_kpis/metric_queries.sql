/* KPI 1 — Referral Session CTR (Customer + Day)
   Logic: session-level CTR = (sessions with load + click) / (sessions with load) */
SELECT
  dd.date_value,
  fes.customer_id,
  COUNT(*) AS sessions_with_page_load,
  COUNT(*) FILTER (WHERE fes.has_click) AS sessions_with_click,
  ROUND(
    (COUNT(*) FILTER (WHERE fes.has_click))::numeric
    / NULLIF(COUNT(*), 0),
    4
  ) AS session_ctr
FROM fact_event_session fes
JOIN dim_date dd
  ON dd.id = fes.date_id
WHERE fes.page_load_at IS NOT NULL
  AND fes.is_invalid_event_type = FALSE
GROUP BY 1, 2
ORDER BY dd.date_value DESC, fes.customer_id
LIMIT 10;

/* Sample output (first 10 rows):
| date_value  | customer_id | sessions_with_page_load | sessions_with_click | session_ctr |
|------------|-------------|--------------------------|---------------------|------------|
| 2022-01-09 | 12          | 1332                     | 148                 | 0.1111     |
| 2022-01-09 | 29          | 1209                     | 141                 | 0.1166     |
| 2022-01-09 | 32          | 1204                     | 146                 | 0.1213     |
| 2022-01-09 | 54          | 1266                     | 139                 | 0.1098     |
| 2022-01-09 | 126         | 1229                     | 126                 | 0.1025     |
| 2022-01-09 | 176         | 1152                     | 133                 | 0.1155     |
| 2022-01-09 | 343         | 1221                     | 160                 | 0.1310     |
| 2022-01-09 | 344         | 1248                     | 137                 | 0.1098     |
| 2022-01-08 | 12          | 1235                     | 140                 | 0.1134     |
| 2022-01-08 | 29          | 1215                     | 127                 | 0.1045     |
*/


/* KPI 2 — Unique User Click Rate (Customer + Week)
   Logic: per customer-week-user, we mark whether user had any load/click and then compute rates on unique users */
WITH base AS (
  SELECT
    fe.customer_id,
    date_trunc('week', dd.date_value)::date AS week_start,
    fe.user_id,
    MAX(CASE WHEN fe.event_type = 'ReferralPageLoad' THEN 1 ELSE 0 END) AS saw_load,
    MAX(CASE WHEN fe.event_type = 'ReferralRecommendClick' THEN 1 ELSE 0 END) AS saw_click
  FROM fact_events_atomic fe
  JOIN dim_date dd
    ON dd.id = fe.date_id
  WHERE fe.is_invalid_event_type = FALSE
    AND fe.user_id IS NOT NULL
  GROUP BY 1, 2, 3
)
SELECT
  customer_id,
  week_start,
  COUNT(*) FILTER (WHERE saw_load = 1) AS unique_loaders,
  COUNT(*) FILTER (WHERE saw_load = 1 AND saw_click = 1) AS unique_clickers,
  ROUND(
    (COUNT(*) FILTER (WHERE saw_load = 1 AND saw_click = 1))::numeric
    / NULLIF(COUNT(*) FILTER (WHERE saw_load = 1), 0),
    4
  ) AS unique_user_click_rate
FROM base
GROUP BY 1, 2
ORDER BY week_start DESC, customer_id
LIMIT 10;

/* Sample output (first 10 rows):
| customer_id | week_start  | unique_loaders | unique_clickers | unique_user_click_rate |
|------------|-------------|----------------|-----------------|------------------------|
| 12         | 2022-01-03  | 99             | 99              | 1.0000                 |
| 29         | 2022-01-03  | 99             | 99              | 1.0000                 |
| 32         | 2022-01-03  | 99             | 99              | 1.0000                 |
| 54         | 2022-01-03  | 99             | 98              | 0.9899                 |
| 126        | 2022-01-03  | 99             | 99              | 1.0000                 |
| 176        | 2022-01-03  | 99             | 99              | 1.0000                 |
| 343        | 2022-01-03  | 99             | 99              | 1.0000                 |
| 344        | 2022-01-03  | 99             | 99              | 1.0000                 |
| 12         | 2021-12-27  | 99             | 97              | 0.9798                 |
| 29         | 2021-12-27  | 99             | 96              | 0.9697                 |
*/

/* KPI 3 — CTR by Day-of-Week + Hour
   Logic: event-level CTR = clicks / page loads for each (day_of_week, hour) bucket */
WITH hourly AS (
  SELECT
    dd.day_of_week AS day_of_week_iso,
    dh.hour_of_day,
    COUNT(*) FILTER (WHERE fe.event_type = 'ReferralPageLoad') AS page_loads,
    COUNT(*) FILTER (WHERE fe.event_type = 'ReferralRecommendClick') AS clicks
  FROM fact_events_atomic fe
  JOIN dim_date dd
    ON dd.id = fe.date_id
  JOIN dim_hour dh
    ON dh.id = fe.hour_id
  WHERE fe.is_invalid_event_type = FALSE
  GROUP BY 1, 2
)
SELECT
  day_of_week_iso,
  hour_of_day,
  page_loads,
  clicks,
  ROUND(clicks::numeric / NULLIF(page_loads, 0), 4) AS event_ctr
FROM hourly
ORDER BY day_of_week_iso, hour_of_day
LIMIT 10;

/* Sample output (first 10 rows):
| day_of_week_iso | hour_of_day | page_loads | clicks | event_ctr |
|-----------------|-------------|------------|--------|----------|
| 1               | 0           | 454        | 41     | 0.0903   |
| 1               | 1           | 407        | 53     | 0.1302   |
| 1               | 2           | 401        | 42     | 0.1047   |
| 1               | 3           | 397        | 45     | 0.1134   |
| 1               | 4           | 395        | 45     | 0.1139   |
| 1               | 5           | 442        | 50     | 0.1131   |
| 1               | 6           | 400        | 55     | 0.1375   |
| 1               | 7           | 415        | 49     | 0.1181   |
| 1               | 8           | 436        | 44     | 0.1009   |
| 1               | 9           | 457        | 50     | 0.1094   |
*/


/* KPI 4 — Median Time-to-Click (Customer + Week)
   Logic: we compute minutes between first load and first click per session and then take the median per customer-week */
WITH valid AS (
  SELECT
    fes.customer_id,
    date_trunc('week', dd.date_value)::date AS week_start,
    (fes.time_to_click_seconds / 60.0) AS minutes_to_click
  FROM fact_event_session fes
  JOIN dim_date dd
    ON dd.id = fes.date_id
  WHERE fes.page_load_at IS NOT NULL
    AND fes.first_click_at IS NOT NULL
    AND fes.first_click_at >= fes.page_load_at
    AND fes.time_to_click_seconds IS NOT NULL
    AND fes.is_invalid_event_type = FALSE
)
SELECT
  customer_id,
  week_start,
  COUNT(*) AS sessions_with_both_events,
  ROUND(
    percentile_cont(0.5) WITHIN GROUP (ORDER BY minutes_to_click)::numeric,
    2
  ) AS median_minutes_to_click
FROM valid
GROUP BY 1, 2
ORDER BY week_start DESC, customer_id
LIMIT 10;

/* Sample output (first 10 rows):
| customer_id | week_start  | sessions_with_both_events | median_minutes_to_click |
|------------|-------------|----------------------------|-------------------------|
| 12         | 2022-01-03  | 997                        | 4.92                    |
| 29         | 2022-01-03  | 959                        | 4.87                    |
| 32         | 2022-01-03  | 999                        | 5.03                    |
| 54         | 2022-01-03  | 897                        | 4.92                    |
| 126        | 2022-01-03  | 960                        | 4.98                    |
| 176        | 2022-01-03  | 953                        | 5.03                    |
| 343        | 2022-01-03  | 1033                       | 5.12                    |
| 344        | 2022-01-03  | 996                        | 4.85                    |
| 12         | 2021-12-27  | 297                        | 5.08                    |
| 29         | 2021-12-27  | 287                        | 5.47                    |
*/


/* KPI 5 — Repeat Engagement Rate (Customer + Week)
   Logic: per customer-week-user we count distinct sessions; repeat = users with >= 2 sessions */
WITH user_week AS (
  SELECT
    fes.customer_id,
    date_trunc('week', dd.date_value)::date AS week_start,
    fes.user_id,
    COUNT(DISTINCT fes.event_id) AS sessions_in_week
  FROM fact_event_session fes
  JOIN dim_date dd
    ON dd.id = fes.date_id
  WHERE fes.user_id IS NOT NULL
    AND fes.page_load_at IS NOT NULL
    AND fes.is_invalid_event_type = FALSE
  GROUP BY 1, 2, 3
)
SELECT
  customer_id,
  week_start,
  COUNT(*) AS active_users,
  COUNT(*) FILTER (WHERE sessions_in_week >= 2) AS repeat_users,
  ROUND(
    (COUNT(*) FILTER (WHERE sessions_in_week >= 2))::numeric
    / NULLIF(COUNT(*), 0),
    4
  ) AS repeat_engagement_rate
FROM user_week
GROUP BY 1, 2
ORDER BY week_start DESC, customer_id
LIMIT 10;

/* 
| customer_id | week_start  | active_users | repeat_users | repeat_engagement_rate |
|------------|-------------|--------------|--------------|------------------------|
| 12         | 2022-01-03  | 99           | 99           | 1.0000                 |
| 29         | 2022-01-03  | 99           | 99           | 1.0000                 |
| 32         | 2022-01-03  | 99           | 99           | 1.0000                 |
| 54         | 2022-01-03  | 99           | 99           | 1.0000                 |
| 126        | 2022-01-03  | 99           | 99           | 1.0000                 |
| 176        | 2022-01-03  | 99           | 99           | 1.0000                 |
| 343        | 2022-01-03  | 99           | 99           | 1.0000                 |
| 344        | 2022-01-03  | 99           | 99           | 1.0000                 |
| 12         | 2021-12-27  | 99           | 99           | 1.0000                 |
| 29         | 2021-12-27  | 99           | 99           | 1.0000                 |
*/


/* KPI 6 — Customer Tiering by 30-day CTR (anchored to max available date)
   Logic: we compute 30-day CTR per customer, label HIGH/LOW using distribution-based thresholds of p75 and p25 cutoffs */ 
WITH anchor AS (
  SELECT MAX(dd.date_value) AS end_date
  FROM fact_event_session fes
  JOIN dim_date dd
    ON dd.id = fes.date_id
),
windowed AS (
  SELECT
    fes.customer_id,
    COUNT(*) AS sessions_with_page_load,
    COUNT(*) FILTER (WHERE fes.has_click) AS sessions_with_click
  FROM fact_event_session fes
  JOIN dim_date dd
    ON dd.id = fes.date_id
  CROSS JOIN anchor a
  WHERE dd.date_value BETWEEN (a.end_date - interval '30 days') AND a.end_date
    AND fes.page_load_at IS NOT NULL
    AND fes.is_invalid_event_type = FALSE
  GROUP BY 1
),
scored AS (
  SELECT
    customer_id,
    sessions_with_page_load,
    sessions_with_click,
    (sessions_with_click::numeric / NULLIF(sessions_with_page_load, 0)) AS session_ctr
  FROM windowed
  WHERE sessions_with_page_load > 0
),
cuts AS (
  SELECT
    percentile_cont(0.25) WITHIN GROUP (ORDER BY session_ctr) AS p25_ctr,
    percentile_cont(0.75) WITHIN GROUP (ORDER BY session_ctr) AS p75_ctr
  FROM scored
)
SELECT
  s.customer_id,
  s.sessions_with_page_load,
  s.sessions_with_click,
  ROUND(s.session_ctr, 4) AS session_ctr_30d,
  CASE
    WHEN s.session_ctr >= c.p75_ctr THEN 'HIGH'
    WHEN s.session_ctr <= c.p25_ctr THEN 'LOW'
    ELSE 'MID'
  END AS performance_tier
FROM scored s
CROSS JOIN cuts c
ORDER BY session_ctr_30d DESC, sessions_with_page_load DESC
LIMIT 10;

/* Sample output (first 10 rows):
Because there are only 8 distinct customers in the dataset, 
so after grouping to “one row per customer,” the result set can’t exceed 8 rows

| customer_id | sessions_with_page_load | sessions_with_click | session_ctr_30d | performance_tier |
|-------------|------------------------|---------------------|-----------------|------------------|
| 343         | 11148                  | 1345                | 0.1206          | HIGH             |
| 32          | 11194                  | 1278                | 0.1142          | HIGH             |
| 12          | 11439                  | 1299                | 0.1136          | MID              |
| 344         | 11284                  | 1260                | 0.1117          | MID              |
| 176         | 11015                  | 1219                | 0.1107          | MID              |
| 126         | 11276                  | 1246                | 0.1105          | MID              |
| 29          | 11309                  | 1248                | 0.1104          | LOW              |
| 54          | 11342                  | 1197                | 0.1055          | LOW              |
*/

/* KPI 7 — Anomalous Session Rate (Customer + Day)
   Logic: share of event rows flagged as anomalous (event_id mapped to multiple customer/user in raw) */

SELECT
  dd.date_value,
  fes.customer_id,
  COUNT(*) AS total_sessions,
  COUNT(*) FILTER (
    WHERE fes.has_multiple_customers = TRUE
       OR fes.has_multiple_users = TRUE
  ) AS anomalous_sessions,
  ROUND(
    (COUNT(*) FILTER (
       WHERE fes.has_multiple_customers = TRUE
          OR fes.has_multiple_users = TRUE
    ))::numeric / NULLIF(COUNT(*), 0),
    4
  ) AS anomalous_session_rate
FROM fact_event_session fes
JOIN dim_date dd
  ON dd.id = fes.date_id
WHERE fes.page_load_at IS NOT NULL
GROUP BY 1, 2
ORDER BY dd.date_value DESC, fes.customer_id
LIMIT 10;

/* Sample output (first 10 rows):
| date_value  | customer_id | total_sessions | anomalous_sessions | anomalous_session_rate |
|-------------|-------------|----------------|-------------------|------------------------|
| 2022-01-09  | 12          | 1332           | 0                 | 0.0000                 |
| 2022-01-09  | 29          | 1209           | 0                 | 0.0000                 |
| 2022-01-09  | 32          | 1204           | 0                 | 0.0000                 |
| 2022-01-09  | 54          | 1266           | 0                 | 0.0000                 |
| 2022-01-09  | 126         | 1229           | 0                 | 0.0000                 |
| 2022-01-09  | 176         | 1152           | 0                 | 0.0000                 |
| 2022-01-09  | 343         | 1221           | 0                 | 0.0000                 |
| 2022-01-09  | 344         | 1248           | 0                 | 0.0000                 |
| 2022-01-08  | 12          | 1236           | 0                 | 0.0000                 |
| 2022-01-08  | 29          | 1215           | 0                 | 0.0000                 |
*/
