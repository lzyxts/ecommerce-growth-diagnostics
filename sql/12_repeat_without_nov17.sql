-- Is the high repeat rate of Nov 16 first-time buyers just the sale peak on the next day?
--
-- For each first-purchase date: how many bought again within 7 / 13 days, how many of them did so
-- on Nov 17, and how many bought again on any other day. Someone who bought on Nov 17 and again
-- later counts in both, so the "other day" rate is not lowered by removing people.
-- next_day_buyers gives the ordinary level of buying again on the very next day.
-- back_within_13_days_not_next_day skips day 1 for every date, so Nov 16 without Nov 17 can be
-- compared with ordinary buyers who also have their next day left out.

WITH first_day AS (
    SELECT user_id, min(event_date) AS first_date
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
later_days AS (
    SELECT DISTINCT f.user_id, f.first_date, e.event_date AS later_date
    FROM first_day f
    JOIN events e ON e.user_id = f.user_id AND e.event_type = 'purchase' AND e.event_date > f.first_date
    WHERE e.event_date <= f.first_date + 13
),
per_buyer AS (
    SELECT
        f.user_id,
        f.first_date,
        coalesce(bool_or(l.later_date = f.first_date + 1), false)                                                AS next_day,
        coalesce(bool_or(l.later_date <= f.first_date + 7), false)                                               AS back_7,
        coalesce(bool_or(l.later_date <= f.first_date + 7 AND l.later_date <> DATE '2019-11-17'), false)         AS back_7_other_day,
        count(l.later_date) > 0                                                                                  AS back_13,
        coalesce(bool_or(l.later_date = DATE '2019-11-17'), false)                                               AS back_on_nov_17,
        coalesce(bool_or(l.later_date <> DATE '2019-11-17'), false)                                              AS back_13_other_day,
        coalesce(bool_or(l.later_date > f.first_date + 1), false)                                                AS back_13_not_next_day
    FROM first_day f
    LEFT JOIN later_days l USING (user_id, first_date)
    WHERE f.first_date BETWEEN DATE '2019-10-21' AND DATE '2019-11-17'   -- full 13 days observed
    GROUP BY f.user_id, f.first_date
)
SELECT
    first_date,
    count(*)                                             AS first_time_buyers,
    count(CASE WHEN next_day          THEN 1 END)        AS next_day_buyers,
    count(CASE WHEN back_7            THEN 1 END)        AS back_within_7_days,
    count(CASE WHEN back_7_other_day  THEN 1 END)        AS back_within_7_days_not_nov_17,
    count(CASE WHEN back_13           THEN 1 END)        AS back_within_13_days,
    count(CASE WHEN back_on_nov_17    THEN 1 END)        AS back_on_nov_17,
    count(CASE WHEN back_13_other_day THEN 1 END)        AS back_within_13_days_not_nov_17,
    count(CASE WHEN back_13_not_next_day THEN 1 END)     AS back_within_13_days_not_next_day
FROM per_buyer
GROUP BY first_date
ORDER BY first_date;
