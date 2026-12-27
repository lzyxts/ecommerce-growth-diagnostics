-- Weekly growth accounting for purchasing users (the North Star population).
--
-- For each week W, every buyer active in W or W-1 falls into exactly one bucket:
--   new          first purchase ever is in W
--   retained     purchased in W and in W-1
--   resurrected  purchased in W, not in W-1, but in some week before W-1
--   churned      purchased in W-1 but not in W   (reported as a positive count)
-- Identity: buyers(W) = buyers(W-1) + new + resurrected - churned
-- Quick ratio = (new + resurrected) / churned; above 1 means the buyer base is growing.
--
-- The first week has no prior week, so its retained/churned/resurrected are undefined (NULL).

WITH buyer_weeks AS (
    SELECT DISTINCT user_id, event_week FROM events WHERE event_type = 'purchase'
),
first_purchase AS (
    SELECT user_id, min(event_week) AS first_week FROM buyer_weeks GROUP BY user_id
),
all_weeks AS (
    SELECT event_week, is_partial_week FROM weeks
),
classified AS (
    SELECT
        w.event_week,
        b.user_id,
        CASE
            WHEN f.first_week = w.event_week THEN 'new'
            WHEN prev.user_id IS NOT NULL    THEN 'retained'
            ELSE                                  'resurrected'
        END AS status
    FROM all_weeks w
    JOIN buyer_weeks b     ON b.event_week = w.event_week
    JOIN first_purchase f  ON f.user_id = b.user_id
    LEFT JOIN buyer_weeks prev
           ON prev.user_id = b.user_id AND prev.event_week = w.event_week - INTERVAL 7 DAY
),
churned AS (
    SELECT w.event_week, count(*) AS churned
    FROM all_weeks w
    JOIN buyer_weeks prev ON prev.event_week = w.event_week - INTERVAL 7 DAY
    LEFT JOIN buyer_weeks cur
           ON cur.user_id = prev.user_id AND cur.event_week = w.event_week
    WHERE cur.user_id IS NULL
    GROUP BY w.event_week
),
summary AS (
    SELECT
        w.event_week,
        w.is_partial_week,
        count(c.user_id)                                  AS buyers,
        count(c.user_id) FILTER (WHERE c.status = 'new')         AS new,
        count(c.user_id) FILTER (WHERE c.status = 'retained')    AS retained,
        count(c.user_id) FILTER (WHERE c.status = 'resurrected') AS resurrected,
        coalesce(any_value(ch.churned), 0)                AS churned,
        w.event_week = (SELECT min(event_week) FROM weeks) AS is_first_week
    FROM all_weeks w
    LEFT JOIN classified c ON c.event_week = w.event_week
    LEFT JOIN churned ch   ON ch.event_week = w.event_week
    GROUP BY w.event_week, w.is_partial_week
)
SELECT
    event_week,
    is_partial_week,
    buyers,
    new,
    CASE WHEN is_first_week THEN NULL ELSE retained END    AS retained,
    CASE WHEN is_first_week THEN NULL ELSE resurrected END AS resurrected,
    CASE WHEN is_first_week THEN NULL ELSE churned END     AS churned,
    CASE WHEN is_first_week THEN NULL
         ELSE round((new + resurrected) / nullif(churned, 0), 2) END AS quick_ratio
FROM summary
ORDER BY event_week;
