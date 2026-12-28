-- Why do buyers first acquired in the sale week come back less often?
--
-- Compares two groups of first-time buyers:
--   * normal: first purchase in the weeks of Oct 21 and Oct 28 (the clean pre-sale cohorts;
--             Nov 4 is left out because its week 1 is the sale week itself)
--   * sale:   first purchase in the week of Nov 11
-- by what their first purchase was, and splits the week-1 repeat-rate gap (Kitagawa) into:
--   * mix_effect:  the sale brought buyers of different products
--   * rate_effect: buyers of the same product type came back less
-- Within one `cut`, mix_effect + rate_effect add up to the total gap (see the 'overall' row).
--
-- rate_effect still includes timing (the week after the sale was quieter for every cohort);
-- 07_repeat_by_first_day.sql tests that separately.

WITH first_order AS (
    SELECT
        user_id,
        min(event_week)                AS cohort_week,
        arg_min(top_category, (event_ts, product_id)) AS top_category,
        arg_min(price_band,   (event_ts, product_id)) AS price_band
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
purchase_weeks AS (
    SELECT DISTINCT user_id, event_week FROM events WHERE event_type = 'purchase'
),
buyers AS (
    SELECT
        CASE WHEN f.cohort_week = DATE '2019-11-11' THEN 'sale' ELSE 'normal' END AS period,
        f.top_category,
        f.price_band,
        f.top_category || ' | ' || f.price_band                                    AS category_and_price,
        CASE WHEN p.user_id IS NULL THEN 0 ELSE 1 END                               AS came_back
    FROM first_order f
    LEFT JOIN purchase_weeks p
      ON p.user_id = f.user_id AND p.event_week = f.cohort_week + 7
    WHERE f.cohort_week IN (DATE '2019-10-21', DATE '2019-10-28', DATE '2019-11-11')
),
long AS (  -- one row per buyer per cut
    SELECT period, 'overall' AS cut, 'all' AS segment, came_back FROM buyers
    UNION ALL SELECT period, 'top_category', top_category, came_back FROM buyers
    UNION ALL SELECT period, 'price_band', price_band, came_back FROM buyers
    UNION ALL SELECT period, 'category_and_price', category_and_price, came_back FROM buyers
),
counts AS (
    SELECT
        cut,
        segment,
        sum(CASE WHEN period = 'normal' THEN 1 ELSE 0 END)         AS normal_buyers,
        sum(CASE WHEN period = 'sale'   THEN 1 ELSE 0 END)         AS sale_buyers,
        sum(CASE WHEN period = 'normal' THEN came_back ELSE 0 END) AS normal_back,
        sum(CASE WHEN period = 'sale'   THEN came_back ELSE 0 END) AS sale_back
    FROM long
    GROUP BY cut, segment
),
rates AS (
    SELECT
        *,
        normal_buyers / nullif(sum(normal_buyers) OVER (PARTITION BY cut), 0) AS normal_share,
        sale_buyers   / nullif(sum(sale_buyers)   OVER (PARTITION BY cut), 0) AS sale_share,
        -- a segment seen in only one period borrows that period's rate, so it counts as mix
        coalesce(normal_back / nullif(normal_buyers, 0), sale_back / nullif(sale_buyers, 0))   AS normal_rate,
        coalesce(sale_back / nullif(sale_buyers, 0), normal_back / nullif(normal_buyers, 0))   AS sale_rate
    FROM counts
)
SELECT
    cut,
    segment,
    CAST(normal_buyers AS BIGINT)                                           AS normal_buyers,
    CAST(sale_buyers AS BIGINT)                                             AS sale_buyers,
    round(normal_share, 4)                                                  AS normal_share,
    round(sale_share, 4)                                                    AS sale_share,
    round(normal_rate, 4)                                                   AS normal_week1_rate,
    round(sale_rate, 4)                                                     AS sale_week1_rate,
    round((sale_share - normal_share) * (normal_rate + sale_rate) / 2, 6)   AS mix_effect,
    round((sale_rate - normal_rate) * (normal_share + sale_share) / 2, 6)   AS rate_effect
FROM rates
ORDER BY cut, sale_buyers DESC, segment;
