-- Monthly revenue with selling_days and revenue_per_selling_day, and the partial December 2011 month excluded so the trend chart cannot show a fake 55% cliff.
SELECT
    DATE_FORMAT(invoicedate, '%Y-%m')                          AS month,
    ROUND(SUM(revenue), 2)                                     AS revenue,
    COUNT(DISTINCT invoice)                                    AS orders,
    COUNT(DISTINCT customer_id)                                AS active_customers,
    COUNT(DISTINCT DATE(invoicedate))                          AS selling_days,
    ROUND(SUM(revenue) / COUNT(DISTINCT DATE(invoicedate)), 2) AS revenue_per_selling_day
FROM sales
WHERE DATE(invoicedate) < '2011-12-01'
GROUP BY month
ORDER BY month;
