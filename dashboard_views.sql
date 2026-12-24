-- Power BI views for the churn dashboard.
-- Run this once with the retail database selected in Workbench, then point Power BI at the six v_ views below instead of pasting SQL.
-- Every view is a plain SELECT. No CTEs and no subqueries in the FROM clause, so Power BI reads them exactly like tables.
-- Two helper views come first (v_customer_features, v_customer_value). You never chart those; the six dashboard views are at the bottom.

USE retail;

-- Helper, from the customer-level logic behind 06, 07, 02b, 03b and 13: one row per customer with everything the dashboard needs.
CREATE OR REPLACE VIEW v_customer_features AS
SELECT
    s.customer_id,
    COUNT(DISTINCT s.invoice)                                                AS invoices,
    SUM(s.revenue)                                                           AS revenue,
    MIN(DATE(s.invoicedate))                                                 AS first_order_date,
    MAX(DATE(s.invoicedate))                                                 AS last_order_date,
    DATEDIFF((SELECT MAX(DATE(invoicedate)) FROM sales),
             MAX(DATE(s.invoicedate)))                                       AS days_since_last_order,
    DATEDIFF(MAX(DATE(s.invoicedate)), MIN(DATE(s.invoicedate)))             AS tenure_days,
    SUBSTRING_INDEX(GROUP_CONCAT(s.country ORDER BY s.invoicedate DESC), ',', 1) AS country,
    NTILE(10) OVER (ORDER BY SUM(s.revenue) DESC)                            AS revenue_decile
FROM sales s
GROUP BY s.customer_id;

-- Helper, from 13: adds the 12 months of revenue before each customer's own last purchase.
CREATE OR REPLACE VIEW v_customer_value AS
SELECT
    f.customer_id,
    f.invoices,
    f.revenue,
    f.first_order_date,
    f.last_order_date,
    f.days_since_last_order,
    f.tenure_days,
    f.country,
    f.revenue_decile,
    (SELECT SUM(s.revenue)
       FROM sales s
      WHERE s.customer_id = f.customer_id
        AND DATE(s.invoicedate) >  DATE_SUB(f.last_order_date, INTERVAL 365 DAY)
        AND DATE(s.invoicedate) <= f.last_order_date)                        AS rev_12m_before_churn
FROM v_customer_features f;

-- From 06_overall_churn_rate.sql: the churn rate card.
CREATE OR REPLACE VIEW v_churn_rate AS
SELECT
    COUNT(*)                                                          AS total_customers,
    SUM(days_since_last_order > 60)                                   AS churned_60,
    ROUND(100.0 * SUM(days_since_last_order > 60)  / COUNT(*), 2)     AS pct_60,
    SUM(days_since_last_order > 90)                                   AS churned_90,
    ROUND(100.0 * SUM(days_since_last_order > 90)  / COUNT(*), 2)     AS pct_90,
    SUM(days_since_last_order > 120)                                  AS churned_120,
    ROUND(100.0 * SUM(days_since_last_order > 120) / COUNT(*), 2)     AS pct_120
FROM v_customer_value;

-- From 01_monthly_revenue.sql: the revenue line, with December 2011 excluded.
CREATE OR REPLACE VIEW v_monthly_revenue AS
SELECT
    DATE_FORMAT(invoicedate, '%Y-%m')                          AS month,
    ROUND(SUM(revenue), 2)                                     AS revenue,
    COUNT(DISTINCT invoice)                                    AS orders,
    COUNT(DISTINCT customer_id)                                AS active_customers,
    COUNT(DISTINCT DATE(invoicedate))                          AS selling_days,
    ROUND(SUM(revenue) / COUNT(DISTINCT DATE(invoicedate)), 2) AS revenue_per_selling_day
FROM sales
WHERE DATE(invoicedate) < '2011-12-01'
GROUP BY month;

-- From 07_churn_rate_by_country.sql: the country bar, 20-customer minimum, Unspecified dropped.
CREATE OR REPLACE VIEW v_country_churn AS
SELECT
    country,
    COUNT(*)                                                  AS customers,
    SUM(days_since_last_order > 90)                           AS churned_90,
    ROUND(100.0 * SUM(days_since_last_order > 90) / COUNT(*), 2) AS churn_rate_90
FROM v_customer_value
WHERE country <> 'Unspecified'
GROUP BY country
HAVING COUNT(*) >= 20
ORDER BY customers DESC;

-- From 02b_churn_rate_by_revenue_decile.sql: churn rate against revenue share, the money chart.
CREATE OR REPLACE VIEW v_churn_by_decile AS
SELECT
    revenue_decile                                                    AS decile,
    COUNT(*)                                                          AS customers,
    ROUND(MIN(revenue), 2)                                            AS min_revenue,
    ROUND(MAX(revenue), 2)                                            AS max_revenue,
    ROUND(100.0 * SUM(days_since_last_order > 90) / COUNT(*), 1)      AS churn_rate_90,
    ROUND(SUM(revenue), 2)                                            AS revenue,
    ROUND(SUM(revenue) * 100.0 / (SELECT SUM(revenue) FROM v_customer_value), 2) AS revenue_share_pct
FROM v_customer_value
GROUP BY revenue_decile
ORDER BY decile;

-- From 03b_churn_rate_one_time_vs_repeat.sql: the one-time versus repeat chart.
CREATE OR REPLACE VIEW v_one_time_vs_repeat AS
SELECT
    CASE WHEN invoices = 1 THEN 'One-time' ELSE 'Repeat' END          AS customer_type,
    COUNT(*)                                                          AS customers,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM v_customer_value), 2) AS pct_of_customers,
    SUM(invoices)                                                     AS total_invoices,
    ROUND(AVG(invoices), 2)                                           AS avg_invoices,
    SUM(CASE WHEN days_since_last_order > 90 THEN 1 ELSE 0 END)       AS churned_90,
    ROUND(100.0 * SUM(CASE WHEN days_since_last_order > 90 THEN 1 ELSE 0 END) / COUNT(*), 1) AS churn_rate_90,
    ROUND(SUM(revenue), 2)                                            AS revenue,
    ROUND(SUM(revenue) * 100.0 / (SELECT SUM(revenue) FROM v_customer_value), 2) AS revenue_share_pct,
    ROUND(AVG(revenue), 2)                                            AS avg_revenue_per_customer
FROM v_customer_value
GROUP BY customer_type
ORDER BY customer_type;

-- From 13_churned_revenue_last_12m.sql: the revenue at risk card.
CREATE OR REPLACE VIEW v_revenue_at_risk AS
SELECT
    COUNT(*)                              AS churned_customers,
    ROUND(SUM(rev_12m_before_churn), 2)   AS annual_revenue_lost,
    ROUND(AVG(rev_12m_before_churn), 2)   AS avg_per_customer
FROM v_customer_value
WHERE days_since_last_order > 90;
