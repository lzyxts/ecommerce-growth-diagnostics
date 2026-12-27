-- Data-quality summary: one row per check. Read this before trusting any later number.

WITH sessions AS (
    SELECT
        user_session,
        bool_or(event_type = 'cart')     AS has_cart,
        bool_or(event_type = 'purchase') AS has_purchase
    FROM events
    WHERE user_session IS NOT NULL
    GROUP BY user_session
)
SELECT 'raw rows'                         AS check_name, (SELECT n FROM raw_row_count)::VARCHAR AS value
UNION ALL SELECT 'rows after de-duplication',  (SELECT count(*) FROM events)
UNION ALL SELECT 'duplicate rows removed',     (SELECT n FROM raw_row_count) - (SELECT count(*) FROM events)
UNION ALL SELECT 'distinct users',             (SELECT count(DISTINCT user_id) FROM events)
UNION ALL SELECT 'distinct sessions',          (SELECT count(DISTINCT user_session) FROM events)
UNION ALL SELECT 'first date',                 (SELECT min(event_date)::VARCHAR FROM events)
UNION ALL SELECT 'last date',                  (SELECT max(event_date)::VARCHAR FROM events)
UNION ALL SELECT 'share of events: view',      (SELECT round(avg((event_type = 'view')::INT), 4)::VARCHAR FROM events)
UNION ALL SELECT 'share of events: cart',      (SELECT round(avg((event_type = 'cart')::INT), 4)::VARCHAR FROM events)
UNION ALL SELECT 'share of events: purchase',  (SELECT round(avg((event_type = 'purchase')::INT), 4)::VARCHAR FROM events)
UNION ALL SELECT 'share missing category_code',(SELECT round(avg((category_code IS NULL)::INT), 4)::VARCHAR FROM events)
UNION ALL SELECT 'share missing brand',        (SELECT round(avg((brand IS NULL)::INT), 4)::VARCHAR FROM events)
UNION ALL SELECT 'share missing user_session', (SELECT round(avg((user_session IS NULL)::INT), 4)::VARCHAR FROM events)
UNION ALL SELECT 'events with price <= 0',     (SELECT count(*) FROM events WHERE price <= 0)
UNION ALL SELECT 'purchase sessions without a cart event (share)',
                 (SELECT round(avg((NOT has_cart)::INT), 4)::VARCHAR FROM sessions WHERE has_purchase)
UNION ALL SELECT 'partial weeks',              (SELECT count(*) FROM weeks WHERE is_partial_week);
