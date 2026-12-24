WITH purchase_days AS (
    SELECT DISTINCT customer_id,
           DATE(invoicedate) AS purchase_date
    FROM sales
),
with_previous AS (
    SELECT customer_id,
           purchase_date,
           LAG(purchase_date) OVER (
               PARTITION BY customer_id
               ORDER BY purchase_date
           ) AS previous_date
    FROM purchase_days
),
gaps AS (
    SELECT customer_id,
           DATEDIFF(purchase_date, previous_date) AS gap_days
    FROM with_previous
    WHERE previous_date IS NOT NULL
)
SELECT
    CASE
        WHEN gap_days <= 30 THEN '1. 0-30 days'
        WHEN gap_days <= 60 THEN '2. 31-60 days'
        WHEN gap_days <= 90 THEN '3. 61-90 days'
        WHEN gap_days <= 120 THEN '4. 91-120 days'
        WHEN gap_days <= 180 THEN '5. 121-180 days'
        ELSE '6. 181+ days'
    END AS gap_bucket,
    COUNT(*) AS purchases,
    ROUND(COUNT(*) / (SELECT COUNT(*) FROM gaps) * 100, 2) AS pct
FROM gaps
GROUP BY gap_bucket
ORDER BY gap_bucket;
