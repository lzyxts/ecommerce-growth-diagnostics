-- Do buyers who purchase more often bring in more GMV, and is it only because they buy more often?
--
-- One row per number of purchases in Oct-Nov (10 = 10 or more). A purchase = a day with at least
-- one order, as in 13_next_purchase_curve.
--   * gmv_per_buyer    = total GMV / buyers. It rises with the count almost by definition.
--   * gmv_per_purchase = total GMV / purchases. This is the part that is not automatic.
--   * first_purchase_gmv = what the same buyers spent on their FIRST purchase. If it is already
--     higher for frequent buyers, they were different from the start, so the pattern is not
--     proof that a second purchase makes people spend more.

WITH purchase_days AS (
    SELECT user_id, event_date, sum(price) AS gmv
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id, event_date
),
per_buyer AS (
    SELECT
        user_id,
        count(*)                  AS purchases,
        sum(gmv)                  AS gmv,
        arg_min(gmv, event_date)  AS first_purchase_gmv
    FROM purchase_days
    GROUP BY user_id
)
SELECT
    least(purchases, 10)                                  AS purchase_count,
    count(*)                                              AS buyers,
    sum(purchases)                                        AS purchases,
    round(sum(gmv), 2)                                    AS total_gmv,
    round(count(*) / sum(count(*)) OVER (), 4)            AS share_of_buyers,
    round(sum(gmv) / sum(sum(gmv)) OVER (), 4)            AS share_of_gmv,
    round(sum(gmv) / count(*), 2)                         AS gmv_per_buyer,
    round(median(gmv), 2)                                 AS median_gmv_per_buyer,
    round(sum(gmv) / sum(purchases), 2)                   AS gmv_per_purchase,
    round(avg(first_purchase_gmv), 2)                     AS first_purchase_gmv
FROM per_buyer
GROUP BY 1
ORDER BY 1;
