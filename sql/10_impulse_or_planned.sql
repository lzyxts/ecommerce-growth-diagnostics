-- Were the Nov 17 first-time buyers impulsive, or had they planned the purchase?
--
-- The logs hold no motive, so this looks for traces of planning: did the buyer open the product,
-- or others in its category, on earlier days? Each group is compared with ordinary first-time
-- buyers (Oct 21 - Nov 1), because a share means nothing without the usual level beside it.
--
-- Lookback is the 7 days before the first purchase, split in two. Sale traffic began on Nov 14,
-- so for Nov 17 buyers "1-3 days before" is already sale browsing. "4-7 days before" is
-- Nov 10-13, i.e. interest that existed before the sale.
--   * item     = the first product bought (earliest purchase; ties go to the lower product_id)
--   * category = that product's category_id, the finest category in the data
--   * medians count products viewed on the purchase day, up to the moment of purchase

WITH first_purchase AS (
    SELECT
        user_id,
        min(event_ts)                                                   AS bought_at,
        CAST(min(event_ts) AS DATE)                                     AS first_date,
        arg_min(product_id,  (event_ts, product_id))                    AS product_id,
        arg_min(category_id, (event_ts, product_id))                    AS category_id
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
buyers AS (
    SELECT
        *,
        CASE
            WHEN first_date BETWEEN DATE '2019-10-21' AND DATE '2019-11-01' THEN '1. Oct 21 - Nov 1'
            WHEN first_date = DATE '2019-11-17'                             THEN '2. Nov 17'
        END AS buyer_group
    FROM first_purchase
    WHERE first_date BETWEEN DATE '2019-10-21' AND DATE '2019-11-01'
       OR first_date = DATE '2019-11-17'
),
per_buyer AS (
    SELECT
        b.buyer_group,
        b.user_id,
        -- before the purchase day
        bool_or(e.event_type = 'view' AND e.event_date BETWEEN b.first_date - 7 AND b.first_date - 1)                                       AS visited_7d,
        bool_or(e.event_type = 'view' AND e.event_date BETWEEN b.first_date - 7 AND b.first_date - 1 AND e.category_id = b.category_id)     AS category_7d,
        bool_or(e.event_type = 'view' AND e.event_date BETWEEN b.first_date - 7 AND b.first_date - 1 AND e.product_id = b.product_id)       AS item_7d,
        bool_or(e.event_type = 'view' AND e.event_date BETWEEN b.first_date - 7 AND b.first_date - 4)                                       AS visited_4_7d,
        bool_or(e.event_type = 'view' AND e.event_date BETWEEN b.first_date - 7 AND b.first_date - 4 AND e.category_id = b.category_id)     AS category_4_7d,
        bool_or(e.event_type = 'view' AND e.event_date BETWEEN b.first_date - 7 AND b.first_date - 4 AND e.product_id = b.product_id)       AS item_4_7d,
        -- on the purchase day, up to the purchase
        count(DISTINCT CASE WHEN e.event_type = 'view' AND e.event_date = b.first_date AND e.event_ts <= b.bought_at
                             AND e.category_id = b.category_id THEN e.product_id END)                                                       AS same_day_category_products,
        -- after the purchase day
        bool_or(e.event_type = 'view'     AND e.event_date BETWEEN b.first_date + 1 AND b.first_date + 13)                                  AS browsed_after,
        bool_or(e.event_type = 'purchase' AND e.event_date BETWEEN b.first_date + 1 AND b.first_date + 13)                                  AS bought_after
    FROM buyers b
    JOIN events e
      ON e.user_id = b.user_id
     AND e.event_date BETWEEN b.first_date - 7 AND b.first_date + 13
    GROUP BY b.buyer_group, b.user_id
)
SELECT
    buyer_group,
    count(*)                                                                                  AS buyers,
    count(CASE WHEN visited_7d    THEN 1 END)                                                 AS visited_store_1_7d_before,
    count(CASE WHEN category_7d   THEN 1 END)                                                 AS viewed_category_1_7d_before,
    count(CASE WHEN item_7d       THEN 1 END)                                                 AS viewed_item_1_7d_before,
    count(CASE WHEN visited_4_7d  THEN 1 END)                                                 AS visited_store_4_7d_before,
    count(CASE WHEN category_4_7d THEN 1 END)                                                 AS viewed_category_4_7d_before,
    count(CASE WHEN item_4_7d     THEN 1 END)                                                 AS viewed_item_4_7d_before,
    median(same_day_category_products)                                                        AS median_same_day_products_in_category,
    count(CASE WHEN browsed_after THEN 1 END)                                                 AS browsed_again_within_13d,
    count(CASE WHEN bought_after  THEN 1 END)                                                 AS bought_again_within_13d,
    -- repeat rate of buyers with and without an earlier look at the category
    count(CASE WHEN category_7d AND bought_after THEN 1 END)                                  AS looked_before_and_bought_again,
    count(CASE WHEN NOT category_7d AND bought_after THEN 1 END)                              AS no_look_and_bought_again
FROM per_buyer
GROUP BY buyer_group
ORDER BY buyer_group;
