-- Country churn with a 20-customer minimum sample and the "Unspecified" data-quality row excluded, so the chart stops showing 100% churn for countries with a handful of customers.
WITH ranked_rows AS (
    SELECT
        customer_id,
        country,
        invoicedate,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY invoicedate DESC
        ) AS rn
    FROM sales
    WHERE country <> 'Unspecified'
),
customer_latest AS (
    SELECT
        customer_id,
        country,
        DATE(invoicedate) AS last_purchase_date
    FROM ranked_rows
    WHERE rn = 1
),
reference AS (
    SELECT MAX(DATE(invoicedate)) AS ref_date
    FROM sales
),
customer_status AS (
    SELECT
        c.customer_id,
        c.country,
        DATEDIFF(r.ref_date, c.last_purchase_date) AS days_since_last
    FROM customer_latest c
    CROSS JOIN reference r
)
SELECT
    country,
    COUNT(*) AS customers,
    SUM(days_since_last > 90) AS churned_90,
    ROUND(100.0 * SUM(days_since_last > 90) / COUNT(*), 2) AS churn_rate_90
FROM customer_status
GROUP BY country
HAVING COUNT(*) >= 20
ORDER BY customers DESC;
