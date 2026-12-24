WITH max_dt AS (
    SELECT MAX(DATE(invoicedate)) AS end_date
    FROM sales
),
cust_orders AS (
    SELECT
        customer_id,
        invoice,
        MIN(DATE(invoicedate)) AS order_date,
        SUM(revenue) AS order_revenue
    FROM sales
    GROUP BY customer_id, invoice
),
ranked_orders AS (
    SELECT
        customer_id,
        invoice,
        order_date,
        order_revenue,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_date ASC, invoice ASC
        ) AS order_rank
    FROM cust_orders
),
first_order_info AS (
    SELECT
        customer_id,
        order_date AS first_order_date,
        order_revenue AS first_order_value
    FROM ranked_orders
    WHERE order_rank = 1
),
cust_last_order AS (
    SELECT
        customer_id,
        MAX(DATE(invoicedate)) AS last_order_date
    FROM sales
    GROUP BY customer_id
),
combined AS (
    SELECT
        f.customer_id,
        f.first_order_value,
        CASE
            WHEN DATEDIFF(m.end_date, l.last_order_date) > 90 THEN 'Churned'
            ELSE 'Active'
        END AS status,
        NTILE(4) OVER (ORDER BY f.first_order_value ASC) AS first_order_quartile
    FROM first_order_info f
    JOIN cust_last_order l
        ON f.customer_id = l.customer_id
    CROSS JOIN max_dt m
    WHERE f.first_order_date <= DATE_SUB(m.end_date, INTERVAL 180 DAY)
)
SELECT
    first_order_quartile,
    CASE first_order_quartile
        WHEN 1 THEN 'Q1 (Smallest)'
        WHEN 2 THEN 'Q2 (Lower-Mid)'
        WHEN 3 THEN 'Q3 (Upper-Mid)'
        WHEN 4 THEN 'Q4 (Largest)'
    END AS order_size_bucket,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
    ROUND(
        SUM(CASE WHEN status = 'Churned' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS churn_rate_pct,
    ROUND(MIN(first_order_value), 2) AS min_first_order,
    ROUND(AVG(first_order_value), 2) AS avg_first_order,
    ROUND(MAX(first_order_value), 2) AS max_first_order
FROM combined
GROUP BY first_order_quartile
ORDER BY first_order_quartile;
