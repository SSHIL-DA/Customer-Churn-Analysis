# 📉 Customer Churn Analysis: UK Online Retail (2009–2011)

I built this end-to-end churn analysis on two years of transaction data from a UK online giftware wholesaler (**UCI Online Retail II**, December 2009 – December 2011).

Instead of stopping at a one-off Jupyter Notebook, I structured this as a repeatable pipeline: a **config-driven Python cleaning script**, **15 modular MySQL queries**, and a **live one-page Power BI dashboard** powered by SQL views.

---

## 📊 Key Findings (5,852 Customers)

* ⏱️ **50.7% Overall Churn (90-Day Window):** Half of all customers did not place an order in the 90 days leading up to **9 December 2011** (the last date in the dataset). Checking 60-day (**58.85%**) and 120-day (**46.74%**) windows shifts that number by roughly 12 percentage points, which shows why a churn rate means very little without its cutoff window.
* 💰 **£2,825,684 in Historical Spend at Risk:** Customers who went inactive accounted for £2.83M in past orders. *Keep in mind this is a historical measurement, not a forecast of lost revenue—transaction logs can't tell us whether buyers switched to a competitor or simply stopped buying.*
* 🔁 **Getting a Second Order Matters Most:** **77.3%** of one-time buyers churn, compared to **40.5%** of repeat buyers. Converting a first-time buyer into a second-time buyer cuts churn risk nearly in half.
* 🎯 **Churn Concentrates in Low-Spend Tiers:** Only **11.9%** of customers in the top revenue decile churned, compared to **80.3%** in the lowest decile.
* 🌍 **Churn Rate vs. Revenue Impact:** The **Netherlands** has the highest churn rate (**72.7%**), but it is a small market. The **United Kingdom**—where most of the revenue actually sits—has a **51.1%** churn rate, making it the bigger priority for retention.
* 📅 **Strong November Seasonality:** Revenue per selling day peaks every **November**. Because buying is so seasonal, churn has to be measured against a fixed cutoff date, and retention outreach belongs in **September and October** rather than December.

---

## ✨ What Makes This Project Different

Most churn projects on GitHub are a single notebook hardcoded to one CSV. I built this one so the cleaning logic is separate from the dataset rules:
* ⚙️ **Config-Driven Cleaning:** `clean_data.py` pulls column names and filtering rules from `config.yaml`. If I point this pipeline at a different retailer's export, I only need to edit the YAML file, not the Python script.
* 🧾 **Full Row-Count Audit Trail:** Every step logs how many rows it removed to `cleaning_report.csv`. All **273,208 rows** dropped between the raw extract and the final tables are accounted for rather than silently filtered out.

---

## 🛠️ Architecture & How to Run

```text
raw CSV (1,067,371 rows)
  └──► clean_data.py (driven by config.yaml)
         ├──► cleaned_sales.csv (776,577 rows)
         ├──► returns.csv (17,586 rows)
         └──► cleaning_report.csv (audit log)
                └──► load_to_mysql.py (database: retail)
                       └──► 15 analytical SQL queries
                              └──► dashboard_views.sql (6 SQL views)
                                     └──► Power BI Dashboard (Live MySQL connection)

Execution Steps
🧹 Clean Data (clean_data.py): Reads config.yaml (file paths, required columns, customer ID rules, cancelled invoice prefixes, product code patterns, and minimum quantity/price thresholds). Applies the rules step by step, checks row counts, exports the clean CSVs, and saves cleaning_report.csv.
🗄️ Load to MySQL (load_to_mysql.py): Loads cleaned_sales.csv and returns.csv into the retail MySQL database in chunks. It reads the database password from the MYSQL_PASSWORD environment variable so credentials stay out of the code.
🔍 Run Analysis (*.sql): Run the 15 numbered SQL files in the repo root against the sales and returns tables.
📈 Build Views & Dashboard (dashboard_views.sql): Creates the six SQL views that feed the Power BI report.
🧮 What the 15 SQL Queries Cover
Theme	Queries	What It Answers
⏳ Defending the Churn Window	04, 05, 06	Checks the time gap between repeat purchases to verify that most repeat orders happen well inside 90 days, then compares 60-, 90-, and 120-day churn rates side by side.
📆 Seasonality & Revenue Base	01, 02	Tracks monthly revenue, orders, active buyers, and revenue per selling day (dropping partial Dec 2011 data so the chart doesn't end in a false cliff), plus revenue share by customer decile.
👥 Who Churns	03, 07, 08, 12	Compares one-time vs. repeat buyers; checks country churn (using a 20-customer minimum so tiny markets don't skew to 100%); tracks monthly cohort retention; tests churn against first-order size.
🕵️ Behavior Around Churn	09, 10, 11	Compares churned vs. active buyers on order count, spend, recency, and tenure at the cutoff date (to avoid leakage); checks return rates vs. churn; builds a product churn index ranking items bought disproportionately by churned buyers.
🚨 Money at Stake	13, 14, 14b	Measures trailing-12-month spend of inactive customers and pulls a prioritized list of at-risk buyers sitting 61–90 days since their last order, ranked by value.
🖥️ Dashboard Design

The Power BI report is a one-page, six-visual summary connected live to MySQL:

🧩 Logic in SQL, Thin Report Layer: The visuals read from six pre-aggregated views (v_churn_rate, v_monthly_revenue, v_country_churn, v_churn_by_decile, v_one_time_vs_repeat, v_revenue_at_risk) instead of raw tables. (Building views also solved a practical issue where the MySQL connector kept dropping long custom SQL queries.)
🚫 No Cross-Filtering: Because each chart pulls from its own independent view with no model relationships between them, clicking a country or segment does not filter the other visuals.
⚖️ Intentional Trade-Off: Normally, I model multi-page reports as a star schema with DAX measures (which I've done in other projects). Here, I kept the heavy logic inside the 15 SQL queries and used Power BI purely to display the results.
⚠️ Limitations & Next Steps
Current Limitations
📌 Descriptive, Not a Loss Forecast: The £2,825,684 figure is historical spend from inactive accounts—not proven lost revenue—since the data doesn't explain why a customer stopped ordering.
📏 Window Sensitivity: Every headline metric depends on the 90-day cutoff. Queries 04–06 back up that choice, but any churn figure should always travel with its window.
🧪 Snapshot vs. Predictive Framing: Measuring churn across the whole customer base works well for describing past performance, whereas a predictive model needs strict feature/label separation (a setup already started in queries 09 and 10 using a cutoff 90 days before the end of the dataset).
🏷️ Static Views & Column Naming: Views don't cross-filter in Power BI. Also, one column in 13_churned_revenue_last_12m.sql is still named annual_revenue_lost—it stores historical trailing-12-month spend of inactive buyers, not a forecast.
Next Steps
🏗️ Star Schema & DAX: Import sales as a fact table alongside Customer, Product, Date, and Country dimension tables in Power BI, and rebuild the KPIs as interactive DAX measures.
🤖 Predictive Churn Model: Train a logistic regression baseline using recency, frequency, spend, and tenure with a time-based train/test split, evaluating it on precision and recall in the top risk decile rather than raw accuracy.

📚 Data Source: UCI Machine Learning Repository – Online Retail II (UK online giftware wholesaler, Dec 2009 – Dec 2011).
