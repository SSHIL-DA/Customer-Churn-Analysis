-- One-time versus repeat buyers with churn rate and revenue share attached, so the group that is 28% of customers but 3% of revenue is visible in one row.
WITH cust AS (
    SELECT
        customer_id,
        COUNT(DISTINCT invoice) AS invoices,
        SUM(revenue)            AS revenue,
        MAX(DATE(invoicedate))  AS last_order
    FROM sales
    GROUP BY customer_id
),
reference AS (
    SELECT MAX(DATE(invoicedate)) AS ref_date
    FROM sales
),
totals AS (
    SELECT
        SUM(revenue) AS total_revenue,
        COUNT(*)     AS total_customers
    FROM cust
)
SELECT
    CASE WHEN c.invoices = 1 THEN 'One-time' ELSE 'Repeat' END AS customer_type,
    COUNT(*)                                                          AS customers,
    ROUND(COUNT(*) * 100.0 / MAX(t.total_customers), 2)               AS pct_of_customers,
    SUM(c.invoices)                                                   AS total_invoices,
    ROUND(AVG(c.invoices), 2)                                         AS avg_invoices,
    SUM(CASE WHEN DATEDIFF(r.ref_date, c.last_order) > 90 THEN 1 ELSE 0 END) AS churned_90,
    ROUND(100.0 * SUM(CASE WHEN DATEDIFF(r.ref_date, c.last_order) > 90 THEN 1 ELSE 0 END) / COUNT(*), 1) AS churn_rate_90,
    ROUND(SUM(c.revenue), 2)                                          AS revenue,
    ROUND(SUM(c.revenue) * 100.0 / MAX(t.total_revenue), 2)           AS revenue_share_pct,
    ROUND(AVG(c.revenue), 2)                                          AS avg_revenue_per_customer
FROM cust c
CROSS JOIN reference r
CROSS JOIN totals t
GROUP BY customer_type
ORDER BY customer_type;
