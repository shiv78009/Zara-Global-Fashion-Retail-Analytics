# Zara Global Fashion Retail Analytics

End-to-end retail analytics on **6.4 million transaction lines** (35 stores, 7 countries, 1 Jan 2023 to 18 Mar 2025): **MySQL** analysis, a **6-page Power BI** dashboard, **Python** EDA and a **Gen AI** weekly store-alert automation.

![SQL](https://img.shields.io/badge/SQL-MySQL-4479A1) ![Power BI](https://img.shields.io/badge/Power%20BI-DAX%20%7C%20Power%20Query-F2C811) ![Python](https://img.shields.io/badge/Python-Pandas%20%7C%20Matplotlib%20%7C%20Seaborn-3776AB) ![Gen AI](https://img.shields.io/badge/Gen%20AI-Prompt%20engineering-black)

---

## Business problem

Which stores, products, discounts and customers make money for the retailer, and where are margin and customers lost? The project answers this in four parts and ends with a recommendation for leadership.

## Key findings

| Area | Finding |
|---|---|
| Growth | Net sales **$282.5M** (gross $299.2M, refunds $16.7M) at a **61.3%** gross margin; 2024 grew **+12.9%** on 2023 and every month of 2024 beat 2023 |
| Markets | China and the US give **53%** of net sales; one store there sells about $15M against $5M to $6.5M in Europe. The UK has the lowest margin (51.7% against about 60.5%) |
| Discounts | Gross margin falls from **65.8%** at full price to **19.5%** at a 60% discount; **$13.5M** of margin was given up |
| Campaigns | The 20% to 45% campaigns each added **$1.3M to $1.9M** margin dollars against the same days before; the 50% Holiday Sale lost $1.3M and the 60% Black Friday $0.4M |
| Products | The top 10 of 26 sub-categories give **65.4%** of net sales; Suits and Blazers earn $89 per unit, Accessories $15 |
| Returns | Return rate is flat at about **5.6%**; discounted items are **not** returned more often (5.46% against 5.62%) |
| Customers | 1.28M active customers, **73.9%** repeat; Champions and Loyal (45% of customers) give **68.8%** of net sales; 192K At Risk customers are worth $43.3M |
| Timing | Saturday and Sunday are **44%** of net sales; 16:00 to 20:59 is **60%** of gross sales |
| Staff | Every one of the 35 stores has exactly 3 more people in `employees.csv` than in `stores.csv` (404 against 299) |

## Project structure

```
Zara-Global-Fashion-Retail-Analytics/
├── README.md
├── 01_sql/
│   ├── zara_capstone_part1_sql.sql          # setup, cleaning, 10 business questions
│   └── zara_part1_sql_analysis.pptx         # queries, outputs and insights
├── 02_power_bi/
│   ├── Zara_PowerBI_Theme.json              # black and white theme
│   ├── zara_powerbi_build_guide.txt         # Power Query, DAX, relationships, page layouts
│   ├── zara_powerbi_dashboard_insights.pptx
│   └── screenshots/                         # one image per dashboard page
├── 03_python_eda/
│   ├── zara_part3_eda.ipynb                 # cleaning, features, charts, hypothesis tests
│   ├── charts/                              # exported chart images
│   └── zara_part3_eda_charts.pptx
├── 04_gen_ai/
│   ├── store_report.py                      # weekly store report + LLM prompt
│   └── prompt_log.md                        # prompt versions, outputs, accuracy check
├── reports/
│   └── summary_insights_report.pdf
└── data/                                    # the raw files are NOT in this repo (see below)
```

## Dataset

Six CSV files from the capstone brief (Global Fashion Retail): `transactions` (6,416,827 rows), `customers` (1,643,306), `products` (17,940), `stores` (35), `employees` (404), `discounts` (181).

The raw files are **not included**: they are about 1 GB and `customers.csv` has personal columns (name, email, phone, date of birth). Download the dataset from the course material and put the files in `data/`. The Power BI model drops the personal columns.

## Metric definitions (used in every part)

| Metric | Definition |
|---|---|
| Exchange rates (fixed) | USD 1.00, EUR 1.08, GBP 1.27, CNY 0.14 |
| Gross sales | Line Total x rate on Sale lines |
| Refunds | Return lines (positive number), duplicate returns removed |
| Net sales | Gross sales - Refunds |
| Gross margin % | (Gross sales - Production Cost x Quantity) / Gross sales |
| Basket value | Gross sales / sale invoices |
| Return rate | Units returned / units sold (value: Refunds / Gross sales) |
| RFM | As of 18 Mar 2025, each scored 1 to 5 with NTILE(5) |

## What is in each part

### Part 1: SQL (MySQL)
Loading 6.4M rows, a cleaning view that removes duplicate returns and converts to USD, indexes, and **10 business questions**: store and country ranking, seasonality with year-over-year growth, discount depth and margin, campaign performance against the days before, category and product ranking, returns, customer behaviour, RFM segmentation, cohort retention, and shopping patterns and staff productivity. Window functions (`LAG`, `RANK`, `DENSE_RANK`, `ROW_NUMBER`, `NTILE`), CTEs, range joins and views are used.

### Part 2: Power BI
A star schema (Transactions with Products, Stores, Customers, Employees, Exchange rates and Date) and **6 interactive pages**: Sales Overview, Product and Category, Discounts and Campaigns, Customers (RFM and cohort heatmap), Returns, Stores and Staff. Includes synced slicers, drill-downs, a drill-through page and a tooltip page. Cleaning is done in Power Query.

### Part 3: Python EDA
Memory-efficient loading in chunks, a data-quality audit of every column, cleaning, feature creation (USD amounts, margin, campaign, age, days to return), a customer table with RFM, 10+ charts and **five tested statements** (deeper discounts cut margin; discounted items are returned more; weekends sell twice a weekday; older customers spend more; new customers fell in 2024). Uses NumPy, Pandas, Matplotlib and Seaborn only.

### Part 4: Generative AI
Prompt engineering (zero-shot, role plus context, few-shot with a fixed output format), an AI check of product-name translations in 5 languages, text-to-SQL tests, and `store_report.py`: a weekly script that flags stores whose net sales fell more than 10% or whose return rate is above 7% and writes a ready-to-paste prompt for store-manager notes.

## Data-quality issues found

- 1,371 duplicate return rows (removed)
- 2,141 returns dated about two years before their sale (kept out of the days-to-return numbers)
- Country and city names in the local language (translated to English)
- Blank size, colour and job title values (filled or labelled)
- Staff count mismatch between `stores.csv` (299) and `employees.csv` (404)

## How to run

1. Put the six CSV files in `data/`.
2. **SQL:** create the database, run section 0 and 1 of `01_sql/zara_capstone_part1_sql.sql`, then the questions one by one (set the MySQL read timeout to 3600 seconds and enable `local_infile`).
3. **Power BI:** follow `02_power_bi/zara_powerbi_build_guide.txt` (Power Query, relationships, DAX, pages).
4. **Python:** set `DATA_DIR` in `zara_part3_eda.ipynb` and run all cells (needs about 8 GB of RAM).
5. **Gen AI:** run `python store_report.py` (or `--scan` to find a week with alerts) and paste the prompt from `store_report.txt` into an LLM.

## Screenshots

Add the dashboard screenshots to `02_power_bi/screenshots/` and show them here:

```
![Sales overview](02_power_bi/screenshots/page1_sales_overview.png)
![Customers](02_power_bi/screenshots/page4_customers.png)
```

## Author

**Shivansh**: Data analytics student. GitHub: [shiv78009](https://github.com/shiv78009)
