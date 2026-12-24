-- Repurchase-gap distribution: replaces the old 62/90/180 day count with the evidence that actually justifies the 90-day churn definition (median gap 32 days, p75 70, 80.6% of repurchases inside 90 days).
WITH purchase_days AS (
    SELECT DISTINCT
        customer_id,
        DATE(invoicedate) AS purchase_date
    FROM sales
),
with_previous AS (
    SELECT
        customer_id,
        purchase_date,
        LAG(purchase_date) OVER (
            PARTITION BY customer_id
            ORDER BY purchase_date
        ) AS previous_date
    FROM purchase_days
),
gaps AS (
    SELECT DATEDIFF(purchase_date, previous_date) AS gap_days
    FROM with_previous
    WHERE previous_date IS NOT NULL
),
ranked AS (
    SELECT
        gap_days,
        ROW_NUMBER() OVER (ORDER BY gap_days) AS rn,
        COUNT(*) OVER () AS total
    FROM gaps
),
percentiles AS (
    SELECT
        MAX(CASE WHEN rn = CEIL(total * 0.50) THEN gap_days END) AS median_gap,
        MAX(CASE WHEN rn = CEIL(total * 0.75) THEN gap_days END) AS p75_gap,
        MAX(CASE WHEN rn = CEIL(total * 0.90) THEN gap_days END) AS p90_gap
    FROM ranked
)
SELECT
    COUNT(*) AS gaps,
    ROUND(AVG(g.gap_days), 1)                            AS mean_gap,
    MAX(p.median_gap)                                    AS median_gap,
    MAX(p.p75_gap)                                       AS p75_gap,
    MAX(p.p90_gap)                                       AS p90_gap,
    ROUND(SUM(g.gap_days <=  30) * 100.0 / COUNT(*), 2)  AS pct_within_30,
    ROUND(SUM(g.gap_days <=  60) * 100.0 / COUNT(*), 2)  AS pct_within_60,
    ROUND(SUM(g.gap_days <=  90) * 100.0 / COUNT(*), 2)  AS pct_within_90,
    ROUND(SUM(g.gap_days <= 120) * 100.0 / COUNT(*), 2)  AS pct_within_120,
    ROUND(SUM(g.gap_days <= 180) * 100.0 / COUNT(*), 2)  AS pct_within_180
FROM gaps g
CROSS JOIN percentiles p;
