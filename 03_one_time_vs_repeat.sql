WITH customer_orders AS (
    SELECT customer_id,
           COUNT(DISTINCT invoice) AS order_count
    FROM sales
    GROUP BY customer_id
)
SELECT
    CASE WHEN order_count = 1 THEN 'one-time' ELSE 'repeat' END AS customer_type,
    COUNT(*) AS customers,
    ROUND(COUNT(*) / (SELECT COUNT(*) FROM customer_orders) * 100, 2) AS pct_of_customers
FROM customer_orders
GROUP BY customer_type;
