-- After the nth purchase, how likely is another one?
--
-- A purchase = a day with at least one order, so an order split over two sessions on the same
-- day is not a "repeat". Every nth purchase gets the same 30 days to be followed by another:
-- only those made by Oct 31 are counted, since the data ends on Nov 30. Without that, late
-- purchases would look like lost buyers just because the data stops.
--
-- purchase_number counts from Oct 1, when the data starts, so some "1st" purchases were made by
-- existing customers. The shares are therefore too high at 1, not a true new-buyer rate.

WITH purchase_days AS (
    SELECT DISTINCT user_id, event_date
    FROM events
    WHERE event_type = 'purchase'
),
numbered AS (
    SELECT
        user_id,
        event_date,
        row_number() OVER (PARTITION BY user_id ORDER BY event_date) AS purchase_number,
        lead(event_date) OVER (PARTITION BY user_id ORDER BY event_date) AS next_date
    FROM purchase_days
)
SELECT
    purchase_number,
    count(*)                                                                             AS buyers,
    count(CASE WHEN next_date <= event_date + 30 THEN 1 END)                             AS bought_again_30d,
    round(count(CASE WHEN next_date <= event_date + 30 THEN 1 END) / count(*), 4)        AS probability_30d,
    median(CASE WHEN next_date <= event_date + 30 THEN next_date - event_date END)       AS median_days_to_next
FROM numbered
WHERE event_date <= DATE '2019-10-31'
GROUP BY purchase_number
ORDER BY purchase_number;
