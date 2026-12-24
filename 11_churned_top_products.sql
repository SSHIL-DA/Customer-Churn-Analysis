-- Product churn index: ranks products by churn-minus-active buyer share instead of revenue, keeps every product with at least 50 buyers, and drops the old WHERE churned_buyers > 0 so the honest near-zero result shows.
WITH max_dt AS (
    SELECT MAX(DATE(invoicedate)) AS end_date
    FROM sales
),
cust_status AS (
    SELECT
        s.customer_id,
        CASE
            WHEN DATEDIFF(m.end_date, MAX(DATE(s.invoicedate))) > 90 THEN 'Churned'
            ELSE 'Active'
        END AS status
    FROM sales s
    CROSS JOIN max_dt m
    GROUP BY s.customer_id, m.end_date
),
group_totals AS (
    SELECT
        SUM(CASE WHEN status = 'Churned' THEN 1 ELSE 0 END) AS total_churned_customers,
        SUM(CASE WHEN status = 'Active' THEN 1 ELSE 0 END) AS total_active_customers
    FROM cust_status
),
product_stats AS (
    SELECT
        s.stockcode,
        MAX(s.description) AS description,
        COUNT(DISTINCT s.customer_id) AS buyers,
        COUNT(DISTINCT CASE WHEN cs.status = 'Churned' THEN s.customer_id END) AS churned_buyers,
        COUNT(DISTINCT CASE WHEN cs.status = 'Active' THEN s.customer_id END) AS active_buyers,
        SUM(CASE WHEN cs.status = 'Churned' THEN s.revenue ELSE 0 END) AS churned_revenue
    FROM sales s
    JOIN cust_status cs
        ON s.customer_id = cs.customer_id
    GROUP BY s.stockcode
    HAVING COUNT(DISTINCT s.customer_id) >= 50
)
SELECT
    p.stockcode,
    p.description,
    p.buyers,
    p.churned_buyers,
    ROUND(p.churned_buyers * 100.0 / NULLIF(gt.total_churned_customers, 0), 2) AS churned_buyer_pct,
    p.active_buyers,
    ROUND(p.active_buyers * 100.0 / NULLIF(gt.total_active_customers, 0), 2) AS active_buyer_pct,
    ROUND(
        (p.churned_buyers * 100.0 / NULLIF(gt.total_churned_customers, 0))
        - (p.active_buyers * 100.0 / NULLIF(gt.total_active_customers, 0)),
        2
    ) AS buyer_pct_diff_churn_minus_active,
    ROUND(p.churned_revenue, 2) AS churned_revenue
FROM product_stats p
CROSS JOIN group_totals gt
ORDER BY buyer_pct_diff_churn_minus_active DESC
LIMIT 15;
