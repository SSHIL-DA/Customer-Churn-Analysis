WITH last_purchase AS (
    SELECT customer_id,
           MAX(DATE(invoicedate)) AS last_purchase_date
    FROM sales
    GROUP BY customer_id
),
reference AS (
    SELECT MAX(DATE(invoicedate)) AS ref_date
    FROM sales
),
customer_status AS (
    SELECT l.customer_id,
           l.last_purchase_date,
           DATEDIFF(r.ref_date, l.last_purchase_date) AS days_since_last
    FROM last_purchase l
    CROSS JOIN reference r
)
SELECT COUNT(*) AS total_customers,
       SUM(days_since_last > 60)  AS churned_60,
       ROUND(100.0 * SUM(days_since_last > 60)  / COUNT(*), 2) AS pct_60,
       SUM(days_since_last > 90)  AS churned_90,
       ROUND(100.0 * SUM(days_since_last > 90)  / COUNT(*), 2) AS pct_90,
       SUM(days_since_last > 120) AS churned_120,
       ROUND(100.0 * SUM(days_since_last > 120) / COUNT(*), 2) AS pct_120
FROM customer_status;
