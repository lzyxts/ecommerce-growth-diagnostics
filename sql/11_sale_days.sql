-- Is Nov 16 part of the same sale as Nov 17, or late-logged purchases from the outage before it?
--
-- One row per hour, Nov 13-18. No purchases were logged from Nov 14 18:09 to Nov 16 08:32,
-- or from Nov 16 15:34 to Nov 17 03:43.
--   * If Nov 16 is real sale demand: purchases follow the hour's traffic, and nearly all have a
--     view of the same product by the same buyer in the 24 hours before.
--   * If it is a backlog written late: a burst right after 08:32, with few recent views.
-- also_bought_nov_17 counts the hour's buyers who bought (again) on Nov 17.

WITH sale_days AS (
    SELECT event_ts, event_date, event_type, user_id, product_id, price
    FROM events
    WHERE event_date BETWEEN DATE '2019-11-12' AND DATE '2019-11-18'
),
views AS (
    SELECT user_id, product_id, event_ts FROM sale_days WHERE event_type = 'view'
),
purchases AS (
    SELECT user_id, product_id, price, event_ts FROM sale_days WHERE event_type = 'purchase'
),
purchase_checked AS (
    -- latest earlier view of the same product by the same buyer
    SELECT p.*, v.event_ts AS last_view
    FROM purchases p
    ASOF LEFT JOIN views v
      ON v.user_id = p.user_id AND v.product_id = p.product_id AND v.event_ts <= p.event_ts
),
buyers_17 AS (
    SELECT DISTINCT user_id FROM purchases WHERE CAST(event_ts AS DATE) = DATE '2019-11-17'
),
purchase_hours AS (
    SELECT
        date_trunc('hour', p.event_ts)                                                      AS event_hour,
        count(*)                                                                            AS purchases,
        count(DISTINCT p.user_id)                                                           AS buyers,
        round(sum(p.price), 2)                                                              AS gmv,
        count(CASE WHEN p.last_view >= p.event_ts - INTERVAL 24 HOUR THEN 1 END)            AS purchases_viewed_24h,
        count(DISTINCT b.user_id)                                                           AS also_bought_nov_17
    FROM purchase_checked p
    LEFT JOIN buyers_17 b ON b.user_id = p.user_id
    GROUP BY 1
),
traffic_hours AS (
    SELECT
        date_trunc('hour', event_ts)                          AS event_hour,
        count(CASE WHEN event_type = 'view' THEN 1 END)       AS views,
        count(CASE WHEN event_type = 'cart' THEN 1 END)       AS carts
    FROM sale_days
    WHERE event_date >= DATE '2019-11-13'
    GROUP BY 1
)
SELECT
    t.event_hour,
    t.views,
    t.carts,
    coalesce(p.purchases, 0)              AS purchases,
    coalesce(p.buyers, 0)                 AS buyers,
    coalesce(p.gmv, 0)                    AS gmv,
    coalesce(p.purchases_viewed_24h, 0)   AS purchases_viewed_24h,
    coalesce(p.also_bought_nov_17, 0)     AS also_bought_nov_17
FROM traffic_hours t
LEFT JOIN purchase_hours p USING (event_hour)
ORDER BY t.event_hour;
