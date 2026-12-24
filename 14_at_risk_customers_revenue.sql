WITH max_dt AS (
    SELECT MAX(DATE(invoicedate)) AS end_date
    FROM sales
),
cust_recency AS (
    SELECT
        s.customer_id,
        MAX(DATE(s.invoicedate)) AS last_order_date,
        DATEDIFF(m.end_date, MAX(DATE(s.invoicedate))) AS days_since_last_order,
        SUM(s.revenue) AS lifetime_revenue
    FROM sales s
    CROSS JOIN max_dt m
    GROUP BY s.customer_id, m.end_date
),
cust_12m AS (
    SELECT
        s.customer_id,
        SUM(s.revenue) AS rev_last_12m
    FROM sales s
    CROSS JOIN max_dt m
    WHERE DATE(s.invoicedate) >= DATE_SUB(m.end_date, INTERVAL 12 MONTH)
      AND DATE(s.invoicedate) <= m.end_date
    GROUP BY s.customer_id
),
at_risk_cust AS (
    SELECT
        cr.customer_id,
        cr.days_since_last_order,
        cr.lifetime_revenue,
        COALESCE(c12.rev_last_12m, 0) AS rev_last_12m
    FROM cust_recency cr
    LEFT JOIN cust_12m c12
        ON cr.customer_id = c12.customer_id
    WHERE cr.days_since_last_order BETWEEN 61 AND 90
)
SELECT
    COUNT(*) AS at_risk_customers,
    ROUND(SUM(lifetime_revenue), 2) AS total_at_risk_lifetime_revenue,
    ROUND(SUM(rev_last_12m), 2) AS total_at_risk_revenue_last_12m,
    ROUND(AVG(lifetime_revenue), 2) AS avg_lifetime_revenue_per_customer
FROM at_risk_cust;
