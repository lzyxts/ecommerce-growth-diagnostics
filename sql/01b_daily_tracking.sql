-- Daily tracking health: one row per day.
-- Use it to find periods where an event type was missing or under-logged before trusting any
-- funnel or trend that spans them.
--   skip_cart_share = share of purchase sessions (by session start date) with no cart event.
--   A step change in it means the cart event's logging changed, not shopper behaviour.

WITH sessions AS (
    SELECT
        user_session,
        min(event_date)                  AS session_date,
        bool_or(event_type = 'cart')     AS has_cart,
        bool_or(event_type = 'purchase') AS has_purchase
    FROM events
    WHERE user_session IS NOT NULL
    GROUP BY user_session
),
daily_sessions AS (
    SELECT
        session_date                                       AS event_date,
        count(*) FILTER (WHERE has_purchase)               AS purchase_sessions,
        round(avg((NOT has_cart)::INT) FILTER (WHERE has_purchase), 4) AS skip_cart_share
    FROM sessions
    GROUP BY session_date
),
daily_events AS (
    SELECT
        event_date,
        count(*) FILTER (WHERE event_type = 'view')     AS views,
        count(*) FILTER (WHERE event_type = 'cart')     AS carts,
        count(*) FILTER (WHERE event_type = 'purchase') AS purchases,
        count(DISTINCT user_id) FILTER (WHERE event_type = 'purchase') AS buyers
    FROM events
    GROUP BY event_date
)
SELECT e.*, s.purchase_sessions, s.skip_cart_share
FROM daily_events e
LEFT JOIN daily_sessions s USING (event_date)
ORDER BY event_date;
