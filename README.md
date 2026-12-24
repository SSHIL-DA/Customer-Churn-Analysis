# Customer Churn Analysis: UK Online Retail, 2009-2011

Churn analysis on two years of transactions from a UK giftware wholesaler (UCI Online Retail II): a Python cleaning pipeline, fifteen SQL queries, and a one-page Power BI dashboard built on MySQL views.

![Power BI dashboard](<img width="1119" height="631" alt="churn_analysis_dashbord" src="https://github.com/user-attachments/assets/a2b94d0b-86cc-467c-8b68-1c53aafcb76c" />
)

## Headline numbers

5,852 customers, December 2009 to December 2011.

- **50.7%** of customers had no purchase in the 90 days ending 9 December 2011, the last date in the dataset. The same audit at 60 days gives 58.85% and at 120 days 46.74%, so the headline moves about twelve points on the definition alone. A churn rate without its window says very little.
- **£2,825,684** is the past spend of the customers who went inactive. It is a measured historical figure, not an estimate of lost revenue: the data does not say whether those customers moved to a competitor or stopped buying altogether.
- Churn is concentrated in low-value customers: about **11.9%** in the highest-spend revenue decile, about **80.3%** in the lowest.
- **One-time buyers churn at 77.3%**, repeat buyers at 40.5%. Getting a customer to a second purchase is the biggest lever in this data.
- The **Netherlands** has the highest churn rate at 72.7%, but it is a small market. The **United Kingdom**, where most of the revenue sits, is at 51.1%. The highest rate is not automatically the biggest problem.
- Revenue per selling day peaks every **November**. The business is strongly seasonal, which is why the churn measure needs a fixed cutoff date, and why retention work belongs in September and October rather than December.

## What makes this different

Most churn projects on GitHub are a notebook that cleans one specific CSV. Here the cleaning is a reusable script: `clean_data.py` takes its column names and filtering rules from `config.yaml`, so pointing it at a different retailer's export means editing the YAML, not the code. It also writes `cleaning_report.csv` at every step, so the 273,208 rows removed between the raw file and the final tables are accounted for rather than silently dropped.

## How to run it

```
raw CSV (1,067,371 rows)
  -> clean_data.py, driven by config.yaml
  -> cleaned_sales.csv (776,577 rows), returns.csv (17,586 rows), cleaning_report.csv
  -> load_to_mysql.py        (database: retail)
  -> fifteen SQL queries
  -> dashboard_views.sql     (six views)
  -> Power BI dashboard
```

1. **Cleaning.** `clean_data.py` takes its rules from `config.yaml`: input file, output directory, required columns, and the filtering rules (customer column, cancelled invoice prefix, product code pattern, minimum quantity and price). Because the rules are in the config, the same script can be pointed at a different dataset by swapping the config rather than editing the code. It applies the rules step by step, asserts the row counts, writes the cleaned tables, and produces `cleaning_report.csv` showing how many rows each step removed.
2. **Loading.** `load_to_mysql.py` loads both CSVs into a MySQL database called `retail`, in chunks. The password is read from the `MYSQL_PASSWORD` environment variable; it is not stored in the code.
3. **Queries.** The fifteen `.sql` files in the repo root run against `sales` and `returns`.
4. **Dashboard.** `dashboard_views.sql` creates the six views the report connects to.

## What the fifteen queries cover

**Is the churn definition defensible?** (04, 05, 06) The 90-day window is not a round number picked at random. Queries 04 and 05 look at the gap between one purchase and the next, and the large majority of repeat purchases happen well inside 90 days. Query 06 then reports the churn rate at 60, 90 and 120 days side by side, which is what shows how far the headline moves on the definition.

**Seasonality and the revenue base** (01, 02) Monthly revenue, orders, active customers and revenue per selling day, with the partial December 2011 month excluded so the trend does not end in a fake cliff. Then revenue split by customer decile, which shows how concentrated the business is.

**Who churns** (03, 07, 08, 12) One-time versus repeat buyers; churn by country with a 20-customer minimum sample, so small countries do not show 100% churn; monthly cohort retention; and churn against the size of a customer's first order.

**Behaviour around churn** (09, 10, 11) Churned versus retained customers on invoice count, revenue, recency and tenure, measured at the cutoff rather than over the whole history; returns versus churn; and a product-level churn index that ranks products by whether churned customers bought them more than active customers did, rather than by revenue.

**Money at stake** (13, 14, 14b) The trailing twelve months of spend by customers who went inactive; the customers sitting 61 to 90 days since their last order, with their lifetime and last-12-month revenue; and a list of those at-risk customers ordered by what they were worth.

## The dashboard

One page, six visuals, connected live to MySQL. Three things about the design:

- The visuals read from six pre-aggregated views (`v_churn_rate`, `v_monthly_revenue`, `v_country_churn`, `v_churn_by_decile`, `v_one_time_vs_repeat`, `v_revenue_at_risk`) rather than from the raw tables. The logic lives in SQL and the report is a thin presentation layer. The MySQL connector kept dropping long SQL statements, so building the logic as views was both a deliberate choice and the practical fix.
- Because each visual sits on its own separate view, there are no relationships between them, so they do not cross-filter. Clicking a country does not filter the other charts.
- The proper version of this is a star schema: import `sales` as a fact table with customer, product, date and country dimensions, and write the measures as DAX. I have built star schemas with DAX in other projects; here the depth is in the fifteen queries behind the six visuals, and the model is the next step.

## Limitations and next steps

- **The £2,825,684 is not a loss estimate.** The dataset records what was bought, not why someone stopped buying. Every number here is descriptive.
- **The 90-day window is a choice.** It is defended in queries 04 to 06, but a different definition gives a different headline, so any churn figure should travel with its window.
- **Churn is measured across the whole base at one point in time.** That is fine for describing the business, but a model needs features at a cutoff and the label in the window after it. Queries 09 and 10 already use that shape: features are taken as of the cutoff date ninety days before the end of the data, and the label is whether the customer bought anything in the 90 days that follow.
- **The dashboard does not cross-filter** (see above). The views were built for presentation, not for a model.
- One column in `13_churned_revenue_last_12m.sql` is still named `annual_revenue_lost`. It holds the trailing-twelve-month spend of customers who stopped buying, which is a historical measurement and not a forecast.
- **Next:** import `sales` as a fact table into a star schema with DAX measures; then a logistic regression on recency, frequency, spend and tenure, with a time-based train/test split and precision and recall at the top decile as the evaluation, rather than accuracy.

Data: UCI Machine Learning Repository, Online Retail II (a UK online giftware wholesaler, December 2009 to December 2011).
