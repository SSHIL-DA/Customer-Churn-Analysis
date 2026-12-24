WITH feat AS (
    SELECT customer_id,
           COUNT(DISTINCT invoice)                       AS invoices,
           SUM(revenue)                                   AS revenue,
           DATEDIFF('2011-09-09', MAX(DATE(invoicedate))) AS recency_days,
           DATEDIFF('2011-09-09', MIN(DATE(invoicedate))) AS tenure_days
    FROM sales
    WHERE DATE(invoicedate) <= '2011-09-09'
    GROUP BY customer_id
),
label AS (
    SELECT DISTINCT customer_id
    FROM sales
    WHERE DATE(invoicedate) >  '2011-09-09'
      AND DATE(invoicedate) <= DATE_ADD('2011-09-09', INTERVAL 90 DAY)
)
SELECT CASE WHEN l.customer_id IS NULL THEN 'Churned' ELSE 'Retained' END AS status,
       COUNT(*)                      AS customers,
       ROUND(AVG(f.invoices), 2)     AS avg_invoices,
       ROUND(AVG(f.revenue), 2)      AS avg_revenue,
       ROUND(AVG(f.recency_days), 0) AS avg_recency_days,
       ROUND(AVG(f.tenure_days), 0)  AS avg_tenure_days
FROM feat f
LEFT JOIN label l ON l.customer_id = f.customer_id
GROUP BY status;