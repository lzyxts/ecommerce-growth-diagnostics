-- Repeat purchases of each first-purchase cohort in money, to sit next to the retention rate.
--
-- One row per cohort week and later week: how many of the cohort bought, and what they spent.
-- gmv_per_cohort_buyer divides by everyone in the cohort, including those who did not return,
-- so it falls when fewer people come back or when they spend less.

WITH first_purchase AS (
    SELECT user_id, min(event_week) AS cohort_week
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
cohort_size AS (
    SELECT cohort_week, count(*) AS cohort_buyers
    FROM first_purchase
    GROUP BY cohort_week
),
spend AS (
    SELECT
        f.cohort_week,
        date_diff('week', f.cohort_week, e.event_week) AS week_offset,
        e.event_week,
        count(DISTINCT e.user_id)                      AS buyers,
        sum(e.price)                                   AS gmv
    FROM first_purchase f
    JOIN events e
      ON e.user_id = f.user_id AND e.event_type = 'purchase'
    GROUP BY f.cohort_week, week_offset, e.event_week
)
SELECT
    s.cohort_week,
    s.week_offset,
    s.event_week,
    w.is_partial_week                     AS event_week_is_partial,
    c.cohort_buyers,
    s.buyers,
    round(s.gmv, 2)                       AS gmv,
    round(s.gmv / c.cohort_buyers, 2)     AS gmv_per_cohort_buyer
FROM spend s
JOIN cohort_size c USING (cohort_week)
JOIN weeks w ON w.event_week = s.event_week
ORDER BY s.cohort_week, s.week_offset;
