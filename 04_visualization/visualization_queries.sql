/* ------------------------------------------------------------
   Visualization 1: Referral Campaign Snapshot (Selected Period)
   ------------------------------------------------------------ */
WITH filtered AS (
  SELECT
    fes.*,
    dd.date_value
  FROM fact_event_session fes
  JOIN dim_date dd ON dd.id = fes.date_id
  WHERE dd.date_value BETWEEN :start_date AND :end_date
    AND (:customer_id IS NULL OR fes.customer_id = :customer_id)
),
time_to_click AS (
  SELECT
    (time_to_click_seconds / 60.0) AS minutes_to_click
  FROM filtered
  WHERE page_load_at IS NOT NULL
    AND first_click_at IS NOT NULL
    AND time_to_click_seconds IS NOT NULL
),
invalid_events AS (
  SELECT COUNT(*) AS invalid_event_rows
  FROM fact_events_atomic fe
  JOIN dim_date dd ON dd.id = fe.date_id
  WHERE dd.date_value BETWEEN :start_date AND :end_date
    AND (:customer_id IS NULL OR fe.customer_id = :customer_id)
    AND fe.is_invalid_event_type = TRUE
)
SELECT
  COUNT(*) AS total_sessions,
  COUNT(*) FILTER (WHERE page_load_at IS NOT NULL) AS sessions_with_page_load,
  COUNT(*) FILTER (WHERE has_click = TRUE) AS sessions_with_click,
  ROUND(
    (COUNT(*) FILTER (WHERE has_click = TRUE))::numeric
    / NULLIF(COUNT(*) FILTER (WHERE page_load_at IS NOT NULL), 0),
    4
  ) AS session_ctr,
  ROUND(
    percentile_cont(0.5) WITHIN GROUP (ORDER BY minutes_to_click)::numeric,
    2
  ) AS median_minutes_to_click,
  (SELECT invalid_event_rows FROM invalid_events) AS invalid_event_rows
FROM filtered;


/* ------------------------------------------------------------
   Visualization 2: Daily Sessions and CTR Trend
   ------------------------------------------------------------ */
SELECT
  dd.date_value,
  COUNT(*) FILTER (WHERE fes.page_load_at IS NOT NULL) AS sessions_with_page_load,
  COUNT(*) FILTER (WHERE fes.has_click = TRUE) AS sessions_with_click,
  ROUND(
    (COUNT(*) FILTER (WHERE fes.has_click = TRUE))::numeric
    / NULLIF(COUNT(*) FILTER (WHERE fes.page_load_at IS NOT NULL), 0),
    4
  ) AS session_ctr
FROM fact_event_session fes
JOIN dim_date dd ON dd.id = fes.date_id
WHERE dd.date_value BETWEEN :start_date AND :end_date
  AND (:customer_id IS NULL OR fes.customer_id = :customer_id)
  AND fes.is_invalid_event_type = FALSE
GROUP BY 1
ORDER BY 1;


/* ------------------------------------------------------------
   Visualization 3: Customer Performance Leaderboard (CTR vs Volume)
   ------------------------------------------------------------ */
WITH windowed AS (
  SELECT
    fes.customer_id,
    COUNT(*) FILTER (WHERE fes.page_load_at IS NOT NULL) AS sessions_with_page_load,
    COUNT(*) FILTER (WHERE fes.has_click = TRUE) AS sessions_with_click
  FROM fact_event_session fes
  JOIN dim_date dd ON dd.id = fes.date_id
  WHERE dd.date_value >= (CURRENT_DATE - INTERVAL '30 days')
    AND fes.is_invalid_event_type = FALSE
  GROUP BY 1
)
SELECT
  customer_id,
  sessions_with_page_load,
  sessions_with_click,
  ROUND(sessions_with_click::numeric / NULLIF(sessions_with_page_load, 0), 4) AS session_ctr_30d
FROM windowed
WHERE sessions_with_page_load > 0
ORDER BY session_ctr_30d DESC, sessions_with_page_load DESC;


/* ------------------------------------------------------------
   Visualization 4: CTR Heatmap by Day-of-Week and Hour
   ------------------------------------------------------------ */
WITH hourly AS (
  SELECT
    dd.day_of_week AS day_of_week_iso,
    dh.hour_of_day,
    COUNT(*) FILTER (WHERE fe.event_type = 'ReferralPageLoad') AS page_loads,
    COUNT(*) FILTER (WHERE fe.event_type = 'ReferralRecommendClick') AS clicks
  FROM fact_events_atomic fe
  JOIN dim_date dd ON dd.id = fe.date_id
  JOIN dim_hour dh ON dh.id = fe.hour_id
  WHERE dd.date_value BETWEEN :start_date AND :end_date
    AND (:customer_id IS NULL OR fe.customer_id = :customer_id)
    AND fe.is_invalid_event_type = FALSE
  GROUP BY 1, 2
)
SELECT
  day_of_week_iso,
  hour_of_day,
  page_loads,
  clicks,
  ROUND(clicks::numeric / NULLIF(page_loads, 0), 4) AS event_ctr
FROM hourly
ORDER BY day_of_week_iso, hour_of_day;


/* ------------------------------------------------------------
   Visualization 5: Funnel Summary (Session-based) + FAQ Context
   ------------------------------------------------------------ */
SELECT
  COUNT(*) FILTER (WHERE fes.page_load_at IS NOT NULL) AS sessions_page_load,
  COUNT(*) FILTER (WHERE fes.has_click = TRUE) AS sessions_recommend_click,
  COUNT(*) FILTER (WHERE fe.event_type = 'FaqClick') AS sessions_with_faq_click
FROM fact_event_session fes
JOIN dim_date dd ON dd.id = fes.date_id
LEFT JOIN fact_events_atomic fe ON fe.event_id = fes.event_id 
  AND fe.event_type = 'FaqClick'
WHERE dd.date_value BETWEEN :start_date AND :end_date
  AND (:customer_id IS NULL OR fes.customer_id = :customer_id)
  AND fes.is_invalid_event_type = FALSE;


/* ------------------------------------------------------------
   Visualization 6: Tracking Health — Invalid Event Types Over Time
   ------------------------------------------------------------ */
WITH daily AS (
  SELECT
    dd.date_value,
    COUNT(*) AS total_events,
    COUNT(*) FILTER (WHERE fe.is_invalid_event_type = TRUE) AS invalid_events
  FROM fact_events_atomic fe
  JOIN dim_date dd ON dd.id = fe.date_id
  WHERE dd.date_value BETWEEN :start_date AND :end_date
  GROUP BY 1
)
SELECT
  date_value,
  total_events,
  invalid_events,
  ROUND(invalid_events::numeric / NULLIF(total_events, 0), 4) AS invalid_event_rate
FROM daily
ORDER BY date_value;


/* ------------------------------------------------------------
   Tracking Health — Invalid Event Types Breakdown
   ------------------------------------------------------------ */
SELECT
  fe.event_type,
  COUNT(*) AS events
FROM fact_events_atomic fe
JOIN dim_date dd ON dd.id = fe.date_id
WHERE dd.date_value BETWEEN :start_date AND :end_date
  AND fe.is_invalid_event_type = TRUE
GROUP BY 1
ORDER BY events DESC;
