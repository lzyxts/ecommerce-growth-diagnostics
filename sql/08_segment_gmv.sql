-- Traffic and money by category and by price band: who takes page views without returning sales?
--
-- The logs have no true impressions (a product shown in a list), so an "impression" here is a
-- `view` event, i.e. a product page opened. Repeat views count every time.
--   * gmv_viewed     = sum of the product price over views
--   * gmv_purchased  = sum of the product price over purchases
--   * avg_price_sold = gmv_purchased / purchases, used to value extra purchases
-- Same clean days as the funnel (Nov 8-13 and Nov 18-30): purchases are missing for part of
-- Nov 14-16, which would understate gmv_purchased.

WITH clean AS (
    SELECT event_type, top_category, price_band, price
    FROM events
    WHERE event_type IN ('view', 'purchase')
      AND event_date BETWEEN DATE '2019-11-08' AND DATE '2019-11-30'
      AND event_date NOT BETWEEN DATE '2019-11-14' AND DATE '2019-11-17'
),
totals AS (
    SELECT
        CASE WHEN GROUPING(top_category) = 0 THEN 'top_category' ELSE 'price_band' END AS cut,
        coalesce(top_category, price_band)                                AS segment,
        count(CASE WHEN event_type = 'view' THEN 1 END)                   AS impressions,
        count(CASE WHEN event_type = 'purchase' THEN 1 END)               AS purchases,
        sum(CASE WHEN event_type = 'view' THEN price ELSE 0 END)          AS gmv_viewed,
        sum(CASE WHEN event_type = 'purchase' THEN price ELSE 0 END)      AS gmv_purchased
    FROM clean
    GROUP BY GROUPING SETS ((top_category), (price_band))
)
SELECT
    cut,
    segment,
    impressions,
    purchases,
    round(gmv_viewed, 2)                                                          AS gmv_viewed,
    round(gmv_purchased, 2)                                                       AS gmv_purchased,
    round(impressions / sum(impressions) OVER (PARTITION BY cut), 4)              AS share_of_impressions,
    round(gmv_viewed / sum(gmv_viewed) OVER (PARTITION BY cut), 4)                AS share_of_gmv_viewed,
    round(gmv_purchased / sum(gmv_purchased) OVER (PARTITION BY cut), 4)          AS share_of_gmv_purchased,
    round(gmv_viewed / nullif(impressions, 0), 2)                                 AS avg_price_viewed,
    round(gmv_purchased / nullif(purchases, 0), 2)                                AS avg_price_sold,
    round(1000 * gmv_purchased / nullif(impressions, 0), 2)                       AS gmv_per_1000_impressions
FROM totals
ORDER BY cut DESC, impressions DESC;
