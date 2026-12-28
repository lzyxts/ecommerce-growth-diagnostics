-- Is the sale cohort's low repeat rate just a quiet week after the sale?
--
-- Weekly cohorts can't answer that: someone who first bought on Sunday has a different "week 1"
-- from someone who first bought on Monday. So this counts days from each buyer's own first purchase.
-- One row per first-purchase date; "back" = bought again on a later day within N days.
-- A window that runs past the end of the data is left NULL rather than understated.

WITH last_day AS (
    SELECT max(event_date) AS d FROM events
),
first_day AS (
    SELECT user_id, min(event_date) AS first_date
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
next_day AS (
    SELECT f.user_id, f.first_date, min(e.event_date) AS next_date
    FROM first_day f
    LEFT JOIN events e
      ON e.user_id = f.user_id AND e.event_type = 'purchase' AND e.event_date > f.first_date
    GROUP BY f.user_id, f.first_date
)
SELECT
    first_date,
    count(*) AS first_time_buyers,
    -- count(CASE ...) so buyers who never came back stay in the denominator as "not back"
    CASE WHEN first_date + 7  <= any_value(l.d) THEN count(CASE WHEN next_date <= first_date + 7  THEN 1 END) END AS back_within_7_days,
    CASE WHEN first_date + 13 <= any_value(l.d) THEN count(CASE WHEN next_date <= first_date + 13 THEN 1 END) END AS back_within_13_days
FROM next_day
CROSS JOIN last_day l
WHERE first_date >= DATE '2019-10-21'   -- earlier dates are full of existing customers (no history before Oct 1)
GROUP BY first_date
ORDER BY first_date;
