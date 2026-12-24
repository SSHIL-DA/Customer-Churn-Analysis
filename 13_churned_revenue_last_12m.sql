WITH max_dt AS (
    SELECT MAX(DATE(invoicedate)) AS end_date FROM sales
),
cust_status AS (
    SELECT s.customer_id,
           MAX(DATE(s.invoicedate)) AS last_order_date,
           CASE WHEN DATEDIFF(m.end_date, MAX(DATE(s.invoicedate))) > 90
                THEN 'Churned' ELSE 'Active' END AS status
    FROM sales s CROSS JOIN max_dt m
    GROUP BY s.customer_id, m.end_date
),
trailing_12m AS (
    SELECT cs.customer_id, SUM(s.revenue) AS rev_12m
    FROM cust_status cs
    JOIN sales s
      ON s.customer_id = cs.customer_id
     AND DATE(s.invoicedate) >  DATE_SUB(cs.last_order_date, INTERVAL 365 DAY)
     AND DATE(s.invoicedate) <= cs.last_order_date
    WHERE cs.status = 'Churned'
    GROUP BY cs.customer_id
)
SELECT COUNT(*)               AS churned_customers,
       ROUND(SUM(rev_12m), 2) AS annual_revenue_lost,
       ROUND(AVG(rev_12m), 2) AS avg_per_customer
FROM trailing_12m;