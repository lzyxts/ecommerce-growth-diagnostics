-- RFM segmentation of buyers, summarised by segment.
--   Recency   = days from last purchase to the day after the data ends (lower is better)
--   Frequency = distinct purchase sessions
--   Monetary  = total purchase value
-- Each is scored 1-5 by quintile (5 = best). With few repeat buyers, many users tie on
-- frequency = 1; NTILE splits ties arbitrarily, so frequency uses fixed thresholds instead.
-- Segment rules are a common starting point; tune them once you see the distribution.

WITH snapshot AS (
    SELECT max(event_date) + 1 AS snapshot_date FROM events
),
buyers AS (
    SELECT
        user_id,
        date_diff('day', max(event_date), (SELECT snapshot_date FROM snapshot)) AS recency_days,
        count(DISTINCT user_session)                                           AS frequency,
        sum(price)                                                             AS monetary
    FROM events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
scored AS (
    SELECT
        *,
        6 - ntile(5) OVER (ORDER BY recency_days) AS r_score,
        CASE
            WHEN frequency >= 5 THEN 5
            WHEN frequency  = 4 THEN 4
            WHEN frequency  = 3 THEN 3
            WHEN frequency  = 2 THEN 2
            ELSE 1
        END                                       AS f_score,
        ntile(5) OVER (ORDER BY monetary)         AS m_score
    FROM buyers
),
segmented AS (
    SELECT
        *,
        CASE
            WHEN r_score >= 4 AND f_score >= 3 THEN '1. Champions'
            WHEN r_score >= 3 AND f_score >= 2 THEN '2. Loyal'
            WHEN r_score >= 4 AND f_score  = 1 THEN '3. New buyers'
            WHEN r_score <= 2 AND f_score >= 2 THEN '4. At risk'
            WHEN r_score  = 3 AND f_score  = 1 THEN '5. Needs attention'
            ELSE                                    '6. Lapsed one-timers'
        END AS segment
    FROM scored
)
SELECT
    segment,
    count(*)                                             AS buyers,
    round(count(*) / sum(count(*)) OVER (), 4)           AS share_of_buyers,
    round(sum(monetary), 2)                              AS revenue,
    round(sum(monetary) / sum(sum(monetary)) OVER (), 4) AS share_of_revenue,
    round(avg(recency_days), 1)                          AS avg_recency_days,
    round(avg(frequency), 2)                             AS avg_purchase_sessions,
    round(sum(monetary) / sum(frequency), 2)             AS avg_order_value
FROM segmented
GROUP BY segment
ORDER BY segment;
