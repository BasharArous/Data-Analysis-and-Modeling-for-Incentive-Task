/* Staging: Cleaned Events */
CREATE TABLE stg_events_clean AS
SELECT
    event_id,
    customer_id,
    user_id,
    fired_at,
    event_type,
    is_invalid_event_type,
    ip,
    email,
    is_invalid_customer,
    is_invalid_user,
    is_invalid_timestamp
FROM (
    SELECT
        event_id,
        customer_id,
        user_id,
        fired_at,
        -- Standardize event_type
        CASE
            WHEN event_type IS NULL OR event_type = '' OR event_type = 'EMPTY_VALUE'
            THEN 'Unknown'
            ELSE event_type
        END AS event_type,
        -- Data quality flags
        CASE
            WHEN event_type IS NULL OR event_type = '' OR event_type = 'EMPTY_VALUE'
            THEN TRUE
            ELSE FALSE
        END AS is_invalid_event_type,
        -- PII fields (nullable)
        ip,
        email,
        -- Derived quality flags
        CASE WHEN customer_id IS NULL OR customer_id <= 0 THEN TRUE ELSE FALSE END AS is_invalid_customer,
        CASE WHEN user_id IS NULL OR user_id <= 0 THEN TRUE ELSE FALSE END AS is_invalid_user,
        CASE WHEN fired_at IS NULL THEN TRUE ELSE FALSE END AS is_invalid_timestamp,
        ROW_NUMBER() OVER (PARTITION BY event_id, event_type ORDER BY fired_at) AS rn
    FROM raw_events
    -- Exclude completely broken rows
    WHERE event_id IS NOT NULL
      AND fired_at IS NOT NULL
) ranked
WHERE rn = 1


/* Data insertion and transformation */

-- Dim User
INSERT INTO dim_user_pii (user_id, ip, email, email_domain)
SELECT DISTINCT
    user_id,
    MAX(ip) AS ip,  -- pick one if multiple
    MAX(email) AS email,
    NULLIF(split_part(MAX(email), '@', 2), '') AS email_domain
FROM stg_events_clean
WHERE user_id IS NOT NULL
GROUP BY user_id
ON CONFLICT (user_id) DO NOTHING;


-- Dim Date
INSERT INTO dim_date (
    date_value, year, quarter, month, day_of_month, day_of_week, week_of_year
)
SELECT
    date_value,
    EXTRACT(year FROM date_value)::int,
    EXTRACT(quarter FROM date_value)::int,
    EXTRACT(month FROM date_value)::int,
    EXTRACT(day FROM date_value)::int,
    EXTRACT(isodow FROM date_value)::int,
    EXTRACT(week FROM date_value)::int
FROM (
    WITH date_bounds AS (
        SELECT
            MIN(fired_at::date) AS min_d,
            MAX(fired_at::date) AS max_d
        FROM raw_events
        WHERE fired_at IS NOT NULL
    )
    SELECT d::date AS date_value
    FROM date_bounds
    CROSS JOIN LATERAL generate_series(min_d, max_d, interval '1 day') AS gs(d)
) dates
ON CONFLICT (date_value) DO NOTHING;


-- Dim Hour
INSERT INTO dim_hour (time_value, hour_of_day)
SELECT
    make_time(h::int, 0, 0)::time AS time_value,
    h::smallint AS hour_of_day
FROM generate_series(0, 23) AS gs(h)
ON CONFLICT (time_value) DO NOTHING;



-- Fact: Atomic Events
INSERT INTO fact_events_atomic (
    event_id, customer_id, user_id, event_type, fired_at, date_id, hour_id, is_invalid_event_type
)
WITH events_enriched AS (
    SELECT
        s.*,
        d.id AS date_id,
        h.id AS hour_id
    FROM stg_events_clean s
    LEFT JOIN dim_date d ON d.date_value = s.fired_at::date
    LEFT JOIN dim_hour h ON h.hour_of_day = EXTRACT(HOUR FROM s.fired_at)::smallint
)
SELECT
    event_id,
    customer_id,
    user_id,
    event_type,
    fired_at,
    date_id,
    hour_id,
    is_invalid_event_type
FROM events_enriched
ON CONFLICT (event_id, event_type) DO NOTHING;



-- Fact: Event Sessions (rollup per event_id)
INSERT INTO fact_event_session (
    event_id, customer_id, user_id, date_id, hour_id, page_load_at, first_click_at,
    has_click, time_to_click_seconds, is_invalid_event_type, has_multiple_customers, has_multiple_users
)
WITH base AS (
    SELECT
        event_id,
        MIN(fired_at) FILTER (WHERE event_type = 'ReferralPageLoad') AS page_load_at,
        MIN(fired_at) FILTER (WHERE event_type = 'ReferralRecommendClick') AS first_click_at,
        COUNT(DISTINCT customer_id) AS customer_cnt,
        COUNT(DISTINCT user_id) AS user_cnt,
        MIN(customer_id) AS customer_id_first,
        MIN(user_id) AS user_id_first,
        BOOL_OR(is_invalid_event_type) AS is_invalid_event_type
    FROM stg_events_clean
    GROUP BY event_id
),
with_times AS (
    SELECT
        b.*,
        (b.first_click_at IS NOT NULL) AS has_click,
        CASE
            WHEN b.page_load_at IS NOT NULL AND b.first_click_at IS NOT NULL
            THEN EXTRACT(EPOCH FROM (b.first_click_at - b.page_load_at))::int
            ELSE NULL
        END AS time_to_click_seconds
    FROM base b
),
with_dims AS (
    SELECT
        w.*,
        d.id AS date_id,
        h.id AS hour_id
    FROM with_times w
    LEFT JOIN dim_date d ON d.date_value = w.page_load_at::date
    LEFT JOIN dim_hour h ON h.hour_of_day = COALESCE(EXTRACT(HOUR FROM w.page_load_at)::smallint, 0)
)
SELECT
    event_id,
    customer_id_first AS customer_id,
    user_id_first AS user_id,
    date_id,
    hour_id,
    page_load_at,
    first_click_at,
    has_click,
    time_to_click_seconds,
    is_invalid_event_type,
    (customer_cnt > 1) AS has_multiple_customers,
    (user_cnt > 1) AS has_multiple_users
FROM with_dims