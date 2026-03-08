
/*
    Exploratory data analysis and quality checks
*/

-- In this part, I will start by data exploration and end with data quality checks

-- High-level exploration: row counts, date range, key cardinalities
SELECT
  COUNT(*)                                   AS total_rows,
  COUNT(DISTINCT event_id)                   AS distinct_event_ids,
  COUNT(DISTINCT (event_id, event_type))     AS distinct_event_id_event_type_pairs,
  COUNT(DISTINCT customer_id)                AS distinct_customers,
  COUNT(DISTINCT user_id)                    AS distinct_users,
  MIN(fired_at)                              AS min_fired_at,
  MAX(fired_at)                              AS max_fired_at
FROM raw_events;

-- Event type distribution (to spot unexpected types like 'EMPTY_VALUE')
SELECT
  event_type,
  COUNT(*) AS events
FROM raw_events
GROUP BY 1
ORDER BY events DESC, event_type;



-- Missing values by field: Here I am treating treating '' and whitespace-only values as "missing" in text columns.

SELECT
  COUNT(*) AS total_rows,

  COUNT(*) FILTER (WHERE event_id IS NULL OR btrim(event_id) = '') AS missing_event_id,
  COUNT(*) FILTER (WHERE customer_id IS NULL)                      AS missing_customer_id,
  COUNT(*) FILTER (WHERE user_id IS NULL)                          AS missing_user_id,
  COUNT(*) FILTER (WHERE fired_at IS NULL)                         AS missing_fired_at,
  COUNT(*) FILTER (WHERE event_type IS NULL OR btrim(event_type) = '') AS missing_event_type,
  COUNT(*) FILTER (WHERE ip IS NULL OR btrim(ip) = '')             AS missing_ip,
  COUNT(*) FILTER (WHERE email IS NULL OR btrim(email) = '')       AS missing_email

FROM raw_events;


/* ------------------------------------------------------------
   Duplicate events:
   Here, I am going to check duplicates at two levels:
     1) Duplicates of the same (event_id, event_type)
     2) Exact row duplicates across all columns
   ------------------------------------------------------------ */

-- Duplicates by (event_id, event_type)
SELECT
  event_id,
  event_type,
  COUNT(*) AS rows_for_pair,
  MIN(fired_at) AS first_seen_at,
  MAX(fired_at) AS last_seen_at
FROM raw_events
GROUP BY 1, 2
HAVING COUNT(*) > 1
ORDER BY rows_for_pair DESC, event_id, event_type;

-- Exact row duplicates (all columns match)
SELECT
  event_id,
  customer_id,
  user_id,
  fired_at,
  event_type,
  ip,
  email,
  COUNT(*) AS duplicate_row_count
FROM raw_events
GROUP BY 1,2,3,4,5,6,7
HAVING COUNT(*) > 1
ORDER BY duplicate_row_count DESC, fired_at;


/* ------------------------------------------------------------
   Invalid / unexpected event types:
   Allow list: (ReferralPageLoad, ReferralRecommendClick, FaqClick)
   ------------------------------------------------------------ */
WITH allowlist AS (
  SELECT unnest(ARRAY['ReferralPageLoad','ReferralRecommendClick','FaqClick']) AS event_type
)
SELECT
  e.event_type,
  COUNT(*) AS events
FROM raw_events e
LEFT JOIN allowlist a
  ON e.event_type = a.event_type
WHERE a.event_type IS NULL
GROUP BY 1
ORDER BY events DESC, event_type;


/* ------------------------------------------------------------
   Data type inconsistencies:
   Here, I am validating raw strings on json table before casting to preview and prevent load failures
   ------------------------------------------------------------ */

-- customer_id/user_id should be integers in raw JSON
SELECT
  COUNT(*) FILTER (WHERE (event_data->>'customer_id') IS NULL OR btrim(event_data->>'customer_id') = '') AS missing_customer_id_raw,
  COUNT(*) FILTER (WHERE (event_data->>'customer_id') IS NOT NULL AND (event_data->>'customer_id') !~ '^\d+$') AS invalid_customer_id_raw,
  COUNT(*) FILTER (WHERE (event_data->>'user_id') IS NULL OR btrim(event_data->>'user_id') = '') AS missing_user_id_raw,
  COUNT(*) FILTER (WHERE (event_data->>'user_id') IS NOT NULL AND (event_data->>'user_id') !~ '^\d+$') AS invalid_user_id_raw
FROM raw_events_staging;

-- fired_at raw format checks (MM/DD/YYYY, HH:MM:SS as specified)
SELECT
  COUNT(*) FILTER (
    WHERE (event_data->>'fired_at') IS NULL OR btrim(event_data->>'fired_at') = ''
  ) AS missing_fired_at_raw,
  COUNT(*) FILTER (
    WHERE (event_data->>'fired_at') IS NOT NULL
      AND (event_data->>'fired_at') !~
        '^(0[1-9]|1[0-2])/(0[1-9]|[12]\d|3[01])/\d{4}, ([01]\d|2[0-3]):[0-5]\d:[0-5]\d$'
  ) AS invalid_fired_at_format_raw
FROM raw_events_staging;

-- Preview malformed fired_at strings
SELECT
  event_data->>'fired_at' AS fired_at_raw,
  COUNT(*) AS rows
FROM raw_events_staging
WHERE (event_data->>'fired_at') IS NOT NULL
  AND (event_data->>'fired_at') !~
    '^(0[1-9]|1[0-2])/(0[1-9]|[12]\d|3[01])/\d{4}, ([01]\d|2[0-3]):[0-5]\d:[0-5]\d$'
GROUP BY 1
ORDER BY rows DESC, fired_at_raw;


/* ------------------------------------------------------------
   fired_at anomalies check in raw_events table:
   Here, I will be looking for Nulls and out-of-range values: future timestamps and very old timestamps.
   ------------------------------------------------------------ */
SELECT
  COUNT(*) FILTER (WHERE fired_at IS NULL) AS null_fired_at,
  COUNT(*) FILTER (WHERE fired_at > (now() + interval '1 day')) AS future_fired_at_gt_1d,
  COUNT(*) FILTER (WHERE fired_at < timestamp with time zone '2000-01-01 00:00:00+00') AS very_old_fired_at
FROM raw_events;


/* ------------------------------------------------------------
   Cross-field anomalies:
   - Same event_id but different customer_id or user_id (unexpected)
   - Same event_id but multiple emails / IPs (suspicious)
   ------------------------------------------------------------ */
SELECT
  event_id,
  COUNT(*) AS rows_for_event_id,
  COUNT(DISTINCT customer_id) AS distinct_customers,
  COUNT(DISTINCT user_id)     AS distinct_users,
  COUNT(DISTINCT email)       AS distinct_emails,
  COUNT(DISTINCT ip)          AS distinct_ips,
  MIN(fired_at)               AS first_seen_at,
  MAX(fired_at)               AS last_seen_at
FROM raw_events
GROUP BY 1
HAVING COUNT(DISTINCT customer_id) > 1
    OR COUNT(DISTINCT user_id) > 1
    OR COUNT(DISTINCT email) > 1
    OR COUNT(DISTINCT ip) > 1
ORDER BY rows_for_event_id DESC, event_id;


/* ------------------------------------------------------------
   IP and email validity checks
   ------------------------------------------------------------ */

-- IPv4/IPv6 pattern check
SELECT
  COUNT(*) FILTER (WHERE ip IS NULL OR btrim(ip) = '') AS missing_ip,
  COUNT(*) FILTER (
    WHERE ip IS NOT NULL AND btrim(ip) <> ''
      AND ip !~* '^((\d{1,3}\.){3}\d{1,3}|([0-9a-f]{0,4}:){2,7}[0-9a-f]{0,4})$'
  ) AS invalid_ip_pattern
FROM raw_events;

-- Emails: check of of format _@_._
SELECT
  COUNT(*) FILTER (WHERE email IS NULL OR btrim(email) = '') AS missing_email,
  COUNT(*) FILTER (
    WHERE email IS NOT NULL AND btrim(email) <> ''
      AND email !~* '^[A-Z0-9._%+\-]+@[A-Z0-9.\-]+\.[A-Z]{2,}$'
  ) AS invalid_email_pattern
FROM raw_events;
