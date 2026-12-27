-- Weekly cohort retention, for two definitions:
--   * all_users: cohort = week of the user's first event; "retained" = any event in week N
--   * buyers:    cohort = week of the user's first purchase; "retained" = another purchase in week N
--
-- Week 0 is always 100%. Cohorts that start in a partial week are flagged so they can be
-- excluded from charts. Later week offsets have fewer cohorts behind them (right-censoring),
-- and an offset that lands in a partial week (offset_week_is_partial) understates retention.

WITH first_activity AS (
    SELECT user_id, min(event_week) AS cohort_week
    FROM events
    GROUP BY user_id
),
first_purchase AS (
    SELECT user_id, min(event_week) AS cohort_week
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
active_weeks AS (
    SELECT DISTINCT user_id, event_week FROM events
),
purchase_weeks AS (
    SELECT DISTINCT user_id, event_week FROM events WHERE event_type = 'purchase'
),
cohort_activity AS (
    SELECT 'all_users' AS cohort_type, f.cohort_week, f.user_id,
           date_diff('week', f.cohort_week, a.event_week) AS week_offset
    FROM first_activity f
    JOIN active_weeks a USING (user_id)
    UNION ALL
    SELECT 'buyers', f.cohort_week, f.user_id,
           date_diff('week', f.cohort_week, p.event_week)
    FROM first_purchase f
    JOIN purchase_weeks p USING (user_id)
),
counts AS (
    SELECT cohort_type, cohort_week, week_offset, count(DISTINCT user_id) AS active_users
    FROM cohort_activity
    GROUP BY ALL
)
SELECT
    c.cohort_type,
    c.cohort_week,
    w.is_partial_week                         AS cohort_week_is_partial,
    c.week_offset,
    ow.is_partial_week                        AS offset_week_is_partial,
    s.active_users                            AS cohort_size,
    c.active_users,
    round(c.active_users / s.active_users, 4) AS retention_rate
FROM counts c
JOIN counts s
  ON s.cohort_type = c.cohort_type AND s.cohort_week = c.cohort_week AND s.week_offset = 0
JOIN weeks w
  ON w.event_week = c.cohort_week
JOIN weeks ow
  ON ow.event_week = c.cohort_week + CAST(7 * c.week_offset AS INTEGER)
ORDER BY c.cohort_type, c.cohort_week, c.week_offset;
