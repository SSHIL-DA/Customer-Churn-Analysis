-- Churn rate by lifetime revenue decile: the money slide. Adds churn rate and revenue share to the decile table so the reader can see the valuable base is stable and the churn sits in the cheap tail.
WITH cust AS (
    SELECT
        customer_id,
        SUM(revenue)           AS lifetime_revenue,
        MAX(DATE(invoicedate)) AS last_order
    FROM sales
    GROUP BY customer_id
),
reference AS (
    SELECT MAX(DATE(invoicedate)) AS ref_date
    FROM sales
),
totals AS (
    SELECT
        SUM(lifetime_revenue) AS total_revenue,
        COUNT(*)              AS total_customers
    FROM cust
),
scored AS (
    SELECT
        c.customer_id,
        c.lifetime_revenue,
        DATEDIFF(r.ref_date, c.last_order) AS days_since_last,
        NTILE(10) OVER (ORDER BY c.lifetime_revenue DESC) AS decile
    FROM cust c
    CROSS JOIN reference r
)
SELECT
    s.decile,
    COUNT(*)                                                   AS customers,
    ROUND(MIN(s.lifetime_revenue), 2)                          AS min_revenue,
    ROUND(MAX(s.lifetime_revenue), 2)                          AS max_revenue,
    ROUND(100.0 * SUM(s.days_since_last > 90) / COUNT(*), 1)   AS churn_rate_90,
    ROUND(SUM(s.lifetime_revenue), 2)                          AS revenue,
    ROUND(SUM(s.lifetime_revenue) * 100.0 / MAX(t.total_revenue), 2) AS revenue_share_pct
FROM scored s
CROSS JOIN totals t
GROUP BY s.decile
ORDER BY s.decile;
