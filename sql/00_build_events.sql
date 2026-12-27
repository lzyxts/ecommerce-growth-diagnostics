-- Build the clean `events` data every later query reads from.
-- {source_glob} is filled in by scripts/run_sql.py.
--
-- Cleaning decisions (report them in the README's Limitations section):
--   * exact duplicate rows are dropped (the raw logs contain some)
--   * event_time is parsed from 'YYYY-MM-DD HH:MM:SS UTC' to a timestamp
--   * top_category = first level of category_code ('electronics.smartphone' -> 'electronics'),
--     'unknown' when category_code is missing
--   * price_band buckets the product price for funnel cuts
--
-- Storage: one month of the Kaggle data is ~40M rows, so only the de-duplicated base columns
-- are stored (events_base). The raw CSV is streamed, never copied, and derived columns live in
-- the `events` view, which costs nothing on disk.

-- Raw row count, kept so the data-quality check can report how many duplicates were removed.
CREATE OR REPLACE TABLE raw_row_count AS
SELECT count(*) AS n
FROM read_csv('{source_glob}', header = true, columns = {
    'event_time': 'VARCHAR', 'event_type': 'VARCHAR', 'product_id': 'BIGINT',
    'category_id': 'BIGINT', 'category_code': 'VARCHAR', 'brand': 'VARCHAR',
    'price': 'DOUBLE', 'user_id': 'BIGINT', 'user_session': 'VARCHAR'
});

CREATE OR REPLACE TABLE events_base AS
SELECT DISTINCT
    CAST(replace(event_time, ' UTC', '') AS TIMESTAMP) AS event_ts,
    event_type,
    product_id,
    category_id,
    category_code,
    brand,
    price,
    user_id,
    user_session
FROM read_csv('{source_glob}', header = true, columns = {
    'event_time': 'VARCHAR', 'event_type': 'VARCHAR', 'product_id': 'BIGINT',
    'category_id': 'BIGINT', 'category_code': 'VARCHAR', 'brand': 'VARCHAR',
    'price': 'DOUBLE', 'user_id': 'BIGINT', 'user_session': 'VARCHAR'
});

CREATE OR REPLACE VIEW events AS
SELECT
    event_ts,
    CAST(event_ts AS DATE)                                 AS event_date,
    CAST(date_trunc('week', event_ts) AS DATE)             AS event_week,  -- weeks start Monday
    event_type,
    product_id,
    category_id,
    category_code,
    coalesce(split_part(category_code, '.', 1), 'unknown') AS top_category,
    brand,
    price,
    CASE
        WHEN price <   25 THEN '1. <$25'
        WHEN price <  100 THEN '2. $25-100'
        WHEN price <  300 THEN '3. $100-300'
        WHEN price < 1000 THEN '4. $300-1000'
        ELSE                   '5. $1000+'
    END                                                    AS price_band,
    user_id,
    user_session
FROM events_base;

-- Weeks with fewer than 7 days of data (first/last week of the extract) are partial.
CREATE OR REPLACE TABLE weeks AS
SELECT
    event_week,
    count(DISTINCT event_date)      AS days_with_data,
    count(DISTINCT event_date) < 7  AS is_partial_week
FROM events
GROUP BY event_week;
