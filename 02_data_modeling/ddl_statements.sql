/*
    Dimensional Moel
*/

-- Note: I left a cleaned staging table definition in the transformation_queries.sql file to keep this one focused on the dimensional model

-- Dim User PII (meant for restricted access)
CREATE TABLE dim_user_pii (
    user_id INTEGER PRIMARY KEY,
    ip TEXT,
    email TEXT,
    email_domain TEXT,
    created_at TIMESTAMP,
    CONSTRAINT valid_email_format CHECK (email ~ '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
);


-- Dim Date
CREATE TABLE dim_date (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    date_value DATE NOT NULL UNIQUE,
    year INTEGER NOT NULL CHECK (year BETWEEN 1900 AND 2100),
    quarter INTEGER NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month INTEGER NOT NULL CHECK (month BETWEEN 1 AND 12),
    day_of_month INTEGER NOT NULL CHECK (day_of_month BETWEEN 1 AND 31),
    day_of_week INTEGER NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    week_of_year INTEGER NOT NULL CHECK (week_of_year BETWEEN 1 AND 53),
    is_weekend BOOLEAN GENERATED ALWAYS AS (day_of_week IN (1, 7)) STORED
);

-- Dim Hour
CREATE TABLE dim_hour (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    time_value TIME NOT NULL UNIQUE,
    hour_of_day SMALLINT NOT NULL UNIQUE CHECK (hour_of_day BETWEEN 0 AND 23),
    is_peak_hour BOOLEAN GENERATED ALWAYS AS (hour_of_day BETWEEN 9 AND 17) STORED
);

-- Fact: Atomic Events
CREATE TABLE fact_events_atomic (
    event_sk BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id TEXT NOT NULL,
    customer_id INTEGER NOT NULL CHECK (customer_id > 0),
    user_id INTEGER REFERENCES dim_user_pii(user_id),
    event_type TEXT NOT NULL CHECK (event_type IN ('ReferralPageLoad', 'ReferralRecommendClick', 'Unknown', 'FaqClick')),
    fired_at TIMESTAMP NOT NULL,
    date_id BIGINT NOT NULL REFERENCES dim_date(id),
    hour_id BIGINT REFERENCES dim_hour(id),
    is_invalid_event_type BOOLEAN NOT NULL DEFAULT FALSE,
    -- Compound uniqueness
    UNIQUE(event_id, event_type)
);



-- Fact: Event Sessions (rollup per event_id)
CREATE TABLE fact_event_session (
    session_sk BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id TEXT NOT NULL,
    customer_id INTEGER NOT NULL CHECK (customer_id > 0),
    user_id INTEGER REFERENCES dim_user_pii(user_id),
    date_id BIGINT REFERENCES dim_date(id),
    hour_id BIGINT REFERENCES dim_hour(id),
    page_load_at TIMESTAMP,
    first_click_at TIMESTAMP CHECK (first_click_at >= page_load_at OR first_click_at IS NULL),
    has_click BOOLEAN NOT NULL DEFAULT FALSE,
    time_to_click_seconds INTEGER CHECK (time_to_click_seconds >= 0 OR time_to_click_seconds IS NULL),
    -- Data quality flags
    is_invalid_event_type BOOLEAN NOT NULL DEFAULT FALSE,
    has_multiple_customers BOOLEAN NOT NULL DEFAULT FALSE,
    has_multiple_users BOOLEAN NOT NULL DEFAULT FALSE
);

