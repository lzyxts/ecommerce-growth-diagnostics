-- Funnel: view -> cart -> purchase.
--
-- Grain: one product within one session ("product-session"). A product-session reaches a
-- stage only if it also reached every earlier stage, so the funnel is strictly decreasing.
-- Purchases with no cart event (see 01_data_quality) fall out at the cart stage, so the
-- strict funnel undercounts purchases. `purchased_any` counts every viewed product-session
-- that ended in a purchase, cart or not; view_to_purchase_any is the conversion to report
-- when the cart event is unreliable.
--
-- Window: only days where every event type was logged completely (see 01b_daily_tracking):
--   * before 2019-11-08 the cart event was under-logged (45-67% of purchase sessions had no cart)
--   * no purchase events were logged from 2019-11-14 18:09 to 2019-11-16 08:32, or from
--     2019-11-16 15:34 to 2019-11-17 03:43, both during a sale, so Nov 14-17 is excluded too
-- That leaves Nov 8-13 and Nov 18-30 (19 days).
--
-- Output: one row per cut (overall, by top category, by price band).

WITH product_sessions AS (
    SELECT
        user_session,
        product_id,
        any_value(top_category)                 AS top_category,
        any_value(price_band)                   AS price_band,
        bool_or(event_type = 'view')            AS viewed,
        bool_or(event_type = 'cart')            AS carted,
        bool_or(event_type = 'purchase')        AS purchased
    FROM events
    WHERE user_session IS NOT NULL
      AND event_date BETWEEN DATE '2019-11-08' AND DATE '2019-11-30'
      AND event_date NOT BETWEEN DATE '2019-11-14' AND DATE '2019-11-17'
    GROUP BY user_session, product_id
),
staged AS (
    SELECT
        top_category,
        price_band,
        viewed                                  AS s1_view,
        viewed AND carted                       AS s2_cart,
        viewed AND carted AND purchased         AS s3_purchase,
        viewed AND purchased                    AS any_purchase
    FROM product_sessions
),
cuts AS (
    SELECT
        CASE
            WHEN GROUPING(top_category) = 0 THEN 'top_category'
            WHEN GROUPING(price_band)   = 0 THEN 'price_band'
            ELSE 'overall'
        END                                     AS cut,
        coalesce(top_category, price_band, 'all') AS segment,
        count(*) FILTER (WHERE s1_view)         AS viewed,
        count(*) FILTER (WHERE s2_cart)         AS carted,
        count(*) FILTER (WHERE s3_purchase)     AS purchased,
        count(*) FILTER (WHERE any_purchase)    AS purchased_any
    FROM staged
    GROUP BY GROUPING SETS ((), (top_category), (price_band))
)
SELECT
    cut,
    segment,
    viewed,
    carted,
    purchased,
    purchased_any,
    round(carted    / nullif(viewed, 0), 4) AS view_to_cart,
    round(purchased / nullif(carted, 0), 4) AS cart_to_purchase,
    round(purchased / nullif(viewed, 0), 4) AS view_to_purchase,
    round(purchased_any / nullif(viewed, 0), 4) AS view_to_purchase_any,
    round(1 - purchased / nullif(purchased_any, 0), 4) AS share_purchases_skipping_cart
FROM cuts
ORDER BY
    CASE cut WHEN 'overall' THEN 0 WHEN 'top_category' THEN 1 ELSE 2 END,
    CASE WHEN cut = 'price_band' THEN segment END,
    viewed DESC;
