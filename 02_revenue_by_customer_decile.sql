WITH customer_revenue AS (
    SELECT customer_id, SUM(revenue) AS total_revenue
    FROM sales
    GROUP BY customer_id
),
ranked AS (
    SELECT customer_id, total_revenue,
           NTILE(10) OVER (ORDER BY total_revenue DESC) AS decile
    FROM customer_revenue
)
SELECT decile,
       COUNT(*) AS customers,
       ROUND(SUM(total_revenue), 2) AS revenue,
       ROUND(SUM(total_revenue) / (SELECT SUM(total_revenue) FROM customer_revenue) * 100, 2) AS pct_of_revenue
FROM ranked
GROUP BY decile
ORDER BY decile;
