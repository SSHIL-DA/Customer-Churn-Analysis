-- Returns versus churn rebuilt on the 2011-09-09 cutoff design, so returns and churn are measured in separate windows and the U-shape shows instead of the old frequency confound.
-- To restrict to customers with at least 3 invoices at the cutoff, uncomment the last WHERE line.
WITH feat AS (
    SELECT
        s.customer_id,
        COUNT(DISTINCT s.invoice) AS invoices
    FROM sales s
    WHERE DATE(s.invoicedate) <= '2011-09-09'
    GROUP BY s.customer_id
),
ret AS (
    SELECT
        customer_id,
        COUNT(DISTINCT invoice) AS return_invoices
    FROM returns
    WHERE DATE(invoicedate) <= '2011-09-09'
    GROUP BY customer_id
),
label AS (
    SELECT DISTINCT customer_id
    FROM sales
    WHERE DATE(invoicedate) >  '2011-09-09'
      AND DATE(invoicedate) <= DATE_ADD('2011-09-09', INTERVAL 90 DAY)
),
banded AS (
    SELECT
        f.customer_id,
        f.invoices,
        COALESCE(r.return_invoices, 0) AS return_invoices,
        CASE
            WHEN COALESCE(r.return_invoices, 0) = 0 THEN 1
            WHEN r.return_invoices * 100.0 / f.invoices <= 15 THEN 2
            WHEN r.return_invoices * 100.0 / f.invoices <= 35 THEN 3
            ELSE 4
        END AS sort_order,
        CASE
            WHEN COALESCE(r.return_invoices, 0) = 0 THEN 'No returns'
            WHEN r.return_invoices * 100.0 / f.invoices <= 15 THEN 'Low Return Rate (<= 15%)'
            WHEN r.return_invoices * 100.0 / f.invoices <= 35 THEN 'Medium Return Rate (15% - 35%)'
            ELSE 'High Return Rate (> 35%)'
        END AS return_rate_group
    FROM feat f
    LEFT JOIN ret r
        ON r.customer_id = f.customer_id
    -- WHERE f.invoices >= 3
)
SELECT
    b.return_rate_group,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN l.customer_id IS NULL THEN 1 ELSE 0 END) AS churned_customers,
    ROUND(
        SUM(CASE WHEN l.customer_id IS NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS churn_rate_pct
FROM banded b
LEFT JOIN label l
    ON l.customer_id = b.customer_id
GROUP BY b.return_rate_group, b.sort_order
ORDER BY b.sort_order;
