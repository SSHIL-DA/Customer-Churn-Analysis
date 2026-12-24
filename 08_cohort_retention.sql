WITH purchase_months AS (
    SELECT DISTINCT
        customer_id,
        DATE_FORMAT(invoicedate, '%Y-%m') AS ym,
        YEAR(invoicedate) * 12 + MONTH(invoicedate) AS month_idx
    FROM sales
    WHERE DATE(invoicedate) < '2011-12-01'
),
first_month AS (
    SELECT customer_id, MIN(ym) AS cohort_month, MIN(month_idx) AS first_idx
    FROM purchase_months GROUP BY customer_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_customers
    FROM first_month GROUP BY cohort_month
),
cohort_activity AS (
    SELECT f.cohort_month,
           p.month_idx - f.first_idx AS month_number,
           COUNT(DISTINCT p.customer_id) AS active_customers
    FROM first_month f
    JOIN purchase_months p ON p.customer_id = f.customer_id
    WHERE p.month_idx >= f.first_idx
    GROUP BY f.cohort_month, p.month_idx - f.first_idx
)
SELECT a.cohort_month, s.cohort_customers, a.month_number, a.active_customers,
       ROUND((a.active_customers * 100.0) / s.cohort_customers, 2) AS retention_pct
FROM cohort_activity a
JOIN cohort_size s ON s.cohort_month = a.cohort_month
ORDER BY a.cohort_month, a.month_number;