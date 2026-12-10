/* =====================================================================
   ZARA GLOBAL FASHION RETAIL - CAPSTONE PART 1 : ADVANCED SQL ANALYSIS
   Name  : Shivansh
   Tool  : MySQL 8 (Workbench)
   Data  : transactions, customers, products, stores, employees, discounts
           (1 Jan 2023 to 18 Mar 2025, 35 stores, 7 countries)

   HOW TO RUN THIS FILE
   - Section 0 (database, tables, loading) was already run once, so it is
     inside a comment block. Only un-comment it for a fresh database.
   - Before starting, check that the row_id column exists:
         SHOW COLUMNS FROM transactions LIKE 'row_id';
   - Section 1 = cleaning + helper tables/views. Select ONLY Section 1 and run
     it once with Ctrl + Shift + Enter (it takes a few minutes).
   - Section 2 has the 10 business questions. Run ONE query at a time
     (select that query, then press Ctrl + Enter). Do not run the whole file
     in one go.
   - Read timeout in Workbench should be 3600 sec
     (Edit > Preferences > SQL Editor), big queries take a few minutes.
   ===================================================================== */


/* =====================================================================
   KEY METRIC DEFINITIONS (these go on slide 1 of the PPT)
   ---------------------------------------------------------------------
   Exchange rates (fixed): 1 USD = 1.00 | 1 EUR = 1.08 | 1 GBP = 1.27 | 1 CNY = 0.14
   Line Total (USD)  = Line Total x rate of its Currency
   Gross sales       = sum of Line Total (USD) on Sale lines
   Refunds           = sum of Line Total (USD) on Return lines (positive number),
                       after removing duplicate returns
   Net sales         = Gross sales - Refunds
   Units sold        = sum of Quantity on Sale lines
   Cost of goods     = Production Cost x Quantity on Sale lines
   Gross margin      = Gross sales - Cost of goods
   Gross margin %    = Gross margin / Gross sales
   Basket value      = Gross sales / number of sale invoices
   Return rate       = units returned / units sold  (and refunds / gross sales for value)
   Active customer   = at least one sale | Repeat customer = 2 or more sale invoices
   RFM as of 18 Mar 2025, each scored 1 to 5 with NTILE(5)

   DATA CLEANING STEPS (also for slide 1)
   1. Loaded 6 CSV files into MySQL (transactions = 6,416,827 rows).
   2. Date came as text, so I made a real DATETIME column (sale_dt).
   3. Found 1,371 duplicate return rows (every column same) and removed them.
   4. Converted every amount to USD using the exchange_rates table.
   5. Country and city names were in local language (China, Espana,
      Deutschland, Munchen ...) so I translated them to English with views.
   6. Blank Size / Color / Customer ID / Job Title were loaded as NULL.
   7. Added indexes on Customer ID, Product ID, Store ID and Date.
   8. sales_detail (joined view) was too slow, so I saved it as a real table
      (sales_detail_t) with STRAIGHT_JOIN and an index on the date.
   ===================================================================== */


/* =====================================================================
   SECTION 0 : DATABASE, TABLES AND LOADING
   ===================================================================== */

/* ---- SECTION 0 IS ALREADY DONE (commented out) ----

-- 0.1 create database (run only once)
CREATE DATABASE IF NOT EXISTS zara_capstone;
USE zara_capstone;

-- 0.2 create tables
CREATE TABLE stores (
  store_id INT PRIMARY KEY,
  country VARCHAR(30),
  city VARCHAR(50),
  store_name VARCHAR(60),
  number_of_employees INT,
  zip_code VARCHAR(10),
  latitude DECIMAL(9,4),
  longitude DECIMAL(9,4)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE employees (
  employee_id INT PRIMARY KEY,
  store_id INT,
  name VARCHAR(80),
  position VARCHAR(40)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE products (
  product_id INT PRIMARY KEY,
  category VARCHAR(20),
  sub_category VARCHAR(40),
  description_pt VARCHAR(150),
  description_de VARCHAR(150),
  description_fr VARCHAR(150),
  description_es VARCHAR(150),
  description_en VARCHAR(150),
  description_zh VARCHAR(150),
  color VARCHAR(30),
  sizes VARCHAR(40),
  production_cost DECIMAL(10,2)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE customers (
  customer_id INT PRIMARY KEY,
  name VARCHAR(100),
  email VARCHAR(150),
  telephone VARCHAR(30),
  city VARCHAR(60),
  country VARCHAR(30),
  gender CHAR(1),
  date_of_birth DATE,
  job_title VARCHAR(100)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE discounts (
  discount_id INT AUTO_INCREMENT PRIMARY KEY,
  start_date DATE,
  end_date DATE,
  discount DECIMAL(3,2),
  description VARCHAR(200),
  category VARCHAR(20),
  sub_category VARCHAR(40)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE exchange_rates (
  currency CHAR(3) PRIMARY KEY,
  rate_to_usd DECIMAL(5,2)
);
INSERT INTO exchange_rates VALUES ('USD',1.00),('EUR',1.08),('GBP',1.27),('CNY',0.14);

CREATE TABLE transactions (
  invoice_id VARCHAR(30),
  line INT,
  customer_id INT,
  product_id INT,
  size VARCHAR(15),
  color VARCHAR(30),
  unit_price DECIMAL(12,2),
  quantity INT,
  date_raw VARCHAR(30),
  discount DECIMAL(3,2),
  line_total DECIMAL(12,2),
  store_id INT,
  employee_id INT,
  currency CHAR(3),
  currency_symbol VARCHAR(5),
  sku VARCHAR(80),
  transaction_type VARCHAR(10),
  payment_method VARCHAR(30),
  invoice_total DECIMAL(12,2)
) DEFAULT CHARSET=utf8mb4;

-- 0.3 load the CSV files (change the folder path to your own folder)
-- run each LOAD only ONCE, otherwise the rows get doubled
SET GLOBAL local_infile = 1;

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Desktop/capston project/Zara Global Fashion Retail/stores.csv'
INTO TABLE stores CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Desktop/capston project/Zara Global Fashion Retail/employees.csv'
INTO TABLE employees CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Desktop/capston project/Zara Global Fashion Retail/products.csv'
INTO TABLE products CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(product_id, category, sub_category, description_pt, description_de, description_fr,
 description_es, description_en, description_zh, @color, @sizes, production_cost)
SET color = NULLIF(@color,''), sizes = NULLIF(@sizes,'');

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Desktop/capston project/Zara Global Fashion Retail/discounts.csv'
INTO TABLE discounts CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(start_date, end_date, discount, description, @cat, @sub)
SET category = NULLIF(@cat,''), sub_category = NULLIF(@sub,'');

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Desktop/capston project/Zara Global Fashion Retail/customers.csv'
INTO TABLE customers CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(customer_id, name, email, telephone, city, country, gender, date_of_birth, @job)
SET job_title = NULLIF(@job,'');

-- biggest file, takes about 2 minutes
LOAD DATA LOCAL INFILE 'C:/Users/DELL/Desktop/python/Zara Global Fashion Retail/transactions.csv'
INTO TABLE transactions CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(invoice_id, line, @cust, product_id, @size, @color, unit_price, quantity,
 date_raw, discount, line_total, store_id, employee_id, currency,
 currency_symbol, sku, transaction_type, payment_method, invoice_total)
SET customer_id = NULLIF(@cust,''),
    size = NULLIF(@size,''),
    color = NULLIF(@color,'');

-- 0.4 check the row counts
-- expected: stores 35, employees 404, products 17940, discounts 181,
--           customers 1643306, transactions 6416827
SELECT 'stores' AS tbl, COUNT(*) AS n FROM stores
UNION ALL SELECT 'employees', COUNT(*) FROM employees
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'discounts', COUNT(*) FROM discounts
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'transactions', COUNT(*) FROM transactions;

-- 0.5 real date column + row id + indexes
-- (these three ALTER / INDEX steps are slow, run them one by one)
ALTER TABLE transactions
  ADD COLUMN sale_dt DATETIME AS (CAST(date_raw AS DATETIME)) STORED;

ALTER TABLE transactions
  ADD COLUMN row_id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY FIRST;

CREATE INDEX idx_tx_customer ON transactions (customer_id);
CREATE INDEX idx_tx_product  ON transactions (product_id);
CREATE INDEX idx_tx_store    ON transactions (store_id);
CREATE INDEX idx_tx_date     ON transactions (sale_dt);
CREATE INDEX idx_tx_invoice  ON transactions (invoice_id, product_id);


---- END OF SECTION 0 ---- */


/* =====================================================================
   SECTION 1 : CLEANING + HELPER OBJECTS
   ===================================================================== */
USE zara_capstone;

-- 1.1 duplicate return rows
-- a return row is a duplicate when every column is the same as another return row.
-- I keep the first one (smallest row_id) and store the ids of the extra ones here.
DROP TABLE IF EXISTS dup_return_rows;
CREATE TABLE dup_return_rows (row_id BIGINT PRIMARY KEY);

INSERT INTO dup_return_rows
SELECT row_id FROM (
  SELECT row_id,
         ROW_NUMBER() OVER (
           PARTITION BY invoice_id, line, customer_id, product_id, size, color,
                        unit_price, quantity, date_raw, discount, line_total,
                        store_id, employee_id
           ORDER BY row_id) AS rn
  FROM transactions
  WHERE transaction_type = 'Return'
) x
WHERE rn > 1;

-- check: should be 1371
SELECT COUNT(*) AS duplicate_returns_removed FROM dup_return_rows;

-- 1.2 sales_clean = transactions without duplicate returns + amount in USD
CREATE OR REPLACE VIEW sales_clean AS
SELECT t.row_id, t.invoice_id, t.line, t.customer_id, t.product_id, t.size, t.color,
       t.unit_price, t.quantity, t.sale_dt, DATE(t.sale_dt) AS sale_date,
       t.discount, t.line_total, t.store_id, t.employee_id, t.currency,
       t.transaction_type, t.payment_method, e.rate_to_usd,
       t.line_total * e.rate_to_usd AS line_total_usd
FROM transactions t
JOIN exchange_rates e ON e.currency = t.currency
LEFT JOIN dup_return_rows d ON d.row_id = t.row_id
WHERE d.row_id IS NULL;

-- check: should be 6416827 - 1371 = 6415456
SELECT COUNT(*) AS rows_in_sales_clean FROM sales_clean;

-- 1.3 stores with English country and city names
CREATE OR REPLACE VIEW stores_en AS
SELECT x.store_id, x.country_en, x.city_en,
       CONCAT('Store ', x.city_en) AS store_name_en,
       x.number_of_employees
FROM (
  SELECT store_id, number_of_employees,
    CASE country WHEN '中国' THEN 'China'
                 WHEN 'España' THEN 'Spain'
                 WHEN 'Deutschland' THEN 'Germany'
                 ELSE country END AS country_en,
    CASE city WHEN '上海' THEN 'Shanghai'
              WHEN '北京' THEN 'Beijing'
              WHEN '广州' THEN 'Guangzhou'
              WHEN '深圳' THEN 'Shenzhen'
              WHEN '重庆' THEN 'Chongqing'
              WHEN 'München' THEN 'Munich'
              WHEN 'Köln' THEN 'Cologne'
              WHEN 'Frankfurt am Main' THEN 'Frankfurt'
              WHEN 'Lisboa' THEN 'Lisbon'
              WHEN 'Sevilla' THEN 'Seville'
              ELSE city END AS city_en
  FROM stores
) x;

-- 1.4 customers view: only the columns I need (no name, email or phone)
CREATE OR REPLACE VIEW customers_en AS
SELECT customer_id, gender, date_of_birth,
       CASE country WHEN '中国' THEN 'China'
                    WHEN 'España' THEN 'Spain'
                    WHEN 'Deutschland' THEN 'Germany'
                    ELSE country END AS country_en
FROM customers;

-- 1.5 sales_detail = sales_clean + product + store info + the metric columns
-- gross_usd / refund_usd / net_usd / units / cost are already split by Sale and Return,
-- so every question below is just a SUM of these columns.
-- (ABS is used so refunds are always a positive number, whatever the sign in the file)
--
-- NOTE: first I made this as a normal VIEW, but with 6.4 million rows MySQL took
-- 28 minutes only to count it (it chose a bad join order). So I save the same result
-- in a real table (sales_detail_t) using STRAIGHT_JOIN (read transactions first),
-- and then sales_detail is just a simple view on top of that table.
DROP VIEW IF EXISTS sales_detail;
DROP TABLE IF EXISTS sales_detail_t;
CREATE TABLE sales_detail_t AS
SELECT STRAIGHT_JOIN
       t.row_id, t.invoice_id, t.customer_id, t.product_id, t.sale_dt,
       t.discount, t.store_id, t.employee_id, t.payment_method, t.transaction_type,
       p.category, p.sub_category, p.description_en, p.production_cost,
       st.country_en, st.city_en, st.store_name_en,
       CASE WHEN t.transaction_type = 'Sale'   THEN t.line_total * e.rate_to_usd ELSE 0 END AS gross_usd,
       CASE WHEN t.transaction_type = 'Return' THEN ABS(t.line_total * e.rate_to_usd) ELSE 0 END AS refund_usd,
       CASE WHEN t.transaction_type = 'Sale'   THEN t.line_total * e.rate_to_usd
            ELSE -ABS(t.line_total * e.rate_to_usd) END AS net_usd,
       CASE WHEN t.transaction_type = 'Sale'   THEN t.quantity ELSE 0 END AS units_sold,
       CASE WHEN t.transaction_type = 'Return' THEN ABS(t.quantity) ELSE 0 END AS units_returned,
       CASE WHEN t.transaction_type = 'Sale'   THEN p.production_cost * t.quantity
            ELSE 0 END AS cogs_usd
FROM transactions t
JOIN exchange_rates e ON e.currency = t.currency
JOIN products  p  ON p.product_id = t.product_id
JOIN stores_en st ON st.store_id  = t.store_id
LEFT JOIN dup_return_rows d ON d.row_id = t.row_id
WHERE d.row_id IS NULL;

ALTER TABLE sales_detail_t ADD PRIMARY KEY (row_id);
CREATE INDEX idx_sd_date ON sales_detail_t (sale_dt);

CREATE VIEW sales_detail AS SELECT * FROM sales_detail_t;

-- check: should be same as sales_clean (if lower, some product or store id is missing)
SELECT COUNT(*) AS rows_in_sales_detail FROM sales_detail;

-- 1.6 sale_ref = one row per sale invoice + product (used to link a return to its sale)
-- return invoice RET-xx-yyy-nnnnnnnn belongs to sale invoice INV-xx-yyy-nnnnnnnn
DROP TABLE IF EXISTS sale_ref;
CREATE TABLE sale_ref AS
SELECT invoice_id, product_id, MIN(sale_dt) AS sale_dt, MAX(discount) AS discount
FROM transactions
WHERE transaction_type = 'Sale'
GROUP BY invoice_id, product_id;
CREATE INDEX idx_saleref ON sale_ref (invoice_id, product_id);

-- 1.7 customer_summary = one row per ACTIVE customer
DROP TABLE IF EXISTS customer_summary;
CREATE TABLE customer_summary AS
SELECT customer_id,
       MIN(CASE WHEN transaction_type = 'Sale' THEN sale_dt END) AS first_sale,
       MAX(CASE WHEN transaction_type = 'Sale' THEN sale_dt END) AS last_sale,
       COUNT(DISTINCT CASE WHEN transaction_type = 'Sale' THEN invoice_id END) AS sale_invoices,
       SUM(units_sold)  AS units,
       SUM(gross_usd)   AS gross_usd,
       SUM(refund_usd)  AS refunds_usd,
       SUM(net_usd)     AS net_usd
FROM sales_detail
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING sale_invoices >= 1;
ALTER TABLE customer_summary ADD PRIMARY KEY (customer_id);

-- 1.8 customer_quarters = which quarters each customer bought in (for cohorts)
-- quarter number qn = year * 4 + quarter
DROP TABLE IF EXISTS customer_quarters;
CREATE TABLE customer_quarters AS
SELECT DISTINCT customer_id, YEAR(sale_dt) * 4 + QUARTER(sale_dt) AS qn
FROM sales_detail
WHERE transaction_type = 'Sale' AND customer_id IS NOT NULL;
CREATE INDEX idx_cq ON customer_quarters (customer_id, qn);


/* =====================================================================
   SECTION 2 : THE 10 BUSINESS QUESTIONS
   ===================================================================== */

/* ---------------------------------------------------------------------
   Q1. STORE AND COUNTRY PERFORMANCE
   For each country and store: net sales, units sold, sale invoices,
   basket value and gross margin %. Rank stores inside their country
   with RANK and name the strongest and weakest store of each country.
   --------------------------------------------------------------------- */
-- (saved as a table so Q1a, Q1b and Q1c do not scan the 6.4 million rows again and again)
DROP VIEW IF EXISTS v_store_summary;
DROP TABLE IF EXISTS v_store_summary;
CREATE TABLE v_store_summary AS
SELECT store_id, country_en, store_name_en,
       SUM(gross_usd)  AS gross_sales,
       SUM(refund_usd) AS refunds,
       SUM(net_usd)    AS net_sales,
       SUM(units_sold) AS units_sold,
       SUM(cogs_usd)   AS cogs,
       COUNT(DISTINCT CASE WHEN transaction_type = 'Sale' THEN invoice_id END) AS sale_invoices
FROM sales_detail
GROUP BY store_id, country_en, store_name_en;

-- Q1a: every store, ranked inside its country
SELECT country_en AS country,
       store_name_en AS store,
       ROUND(net_sales)                                   AS net_sales_usd,
       units_sold,
       sale_invoices,
       ROUND(gross_sales / sale_invoices, 2)              AS basket_value_usd,
       ROUND((gross_sales - cogs) / gross_sales * 100, 2) AS gross_margin_pct,
       RANK() OVER (PARTITION BY country_en ORDER BY net_sales DESC) AS rank_in_country
FROM v_store_summary
ORDER BY country_en, rank_in_country;

-- Q1b: country level totals
SELECT country_en AS country,
       COUNT(*)                                           AS stores,
       ROUND(SUM(net_sales))                              AS net_sales_usd,
       SUM(units_sold)                                    AS units_sold,
       SUM(sale_invoices)                                 AS sale_invoices,
       ROUND(SUM(gross_sales) / SUM(sale_invoices), 2)    AS basket_value_usd,
       ROUND((SUM(gross_sales) - SUM(cogs)) / SUM(gross_sales) * 100, 2) AS gross_margin_pct
FROM v_store_summary
GROUP BY country_en
ORDER BY net_sales_usd DESC;

-- Q1c: strongest and weakest store in each country
WITH ranked AS (
  SELECT country_en, store_name_en, net_sales,
         RANK() OVER (PARTITION BY country_en ORDER BY net_sales DESC) AS rnk,
         COUNT(*) OVER (PARTITION BY country_en) AS n_stores
  FROM v_store_summary
)
SELECT country_en AS country,
       MAX(CASE WHEN rnk = 1        THEN store_name_en END) AS strongest_store,
       ROUND(MAX(CASE WHEN rnk = 1        THEN net_sales END)) AS strongest_net_sales,
       MAX(CASE WHEN rnk = n_stores THEN store_name_en END) AS weakest_store,
       ROUND(MAX(CASE WHEN rnk = n_stores THEN net_sales END)) AS weakest_net_sales
FROM ranked
GROUP BY country_en
ORDER BY country_en;


/* ---------------------------------------------------------------------
   Q2. SALES TREND AND SEASONALITY
   Monthly net sales for 2023 and 2024 with year over year growth for the
   same month (LAG). Three peak months, weakest month, and how much of
   December sales came at a discount.
   --------------------------------------------------------------------- */
-- Q2a: monthly net sales + YoY growth
WITH monthly AS (
  SELECT YEAR(sale_dt) AS yr, MONTH(sale_dt) AS mth, SUM(net_usd) AS net_sales
  FROM sales_detail
  WHERE sale_dt >= '2023-01-01' AND sale_dt < '2025-01-01'
  GROUP BY YEAR(sale_dt), MONTH(sale_dt)
)
SELECT yr AS year_no, mth AS month_no,
       ROUND(net_sales) AS net_sales_usd,
       ROUND(LAG(net_sales) OVER (PARTITION BY mth ORDER BY yr)) AS same_month_last_year,
       ROUND((net_sales / LAG(net_sales) OVER (PARTITION BY mth ORDER BY yr) - 1) * 100, 2) AS yoy_growth_pct
FROM monthly
ORDER BY yr, mth;

-- Q2b: three peak months and the weakest month (of the 24 months)
WITH monthly AS (
  SELECT YEAR(sale_dt) AS yr, MONTH(sale_dt) AS mth, SUM(net_usd) AS net_sales
  FROM sales_detail
  WHERE sale_dt >= '2023-01-01' AND sale_dt < '2025-01-01'
  GROUP BY YEAR(sale_dt), MONTH(sale_dt)
),
ranked AS (
  SELECT yr, mth, net_sales,
         RANK() OVER (ORDER BY net_sales DESC) AS rank_high,
         RANK() OVER (ORDER BY net_sales ASC)  AS rank_low
  FROM monthly
)
SELECT CASE WHEN rank_high <= 3 THEN 'Peak month' ELSE 'Weakest month' END AS what,
       yr AS year_no, mth AS month_no, ROUND(net_sales) AS net_sales_usd
FROM ranked
WHERE rank_high <= 3 OR rank_low = 1
ORDER BY rank_high;

-- Q2c: how much of December came at a discount
SELECT YEAR(sale_dt) AS year_no,
       ROUND(SUM(gross_usd)) AS december_gross_sales_usd,
       ROUND(SUM(CASE WHEN discount > 0 THEN gross_usd ELSE 0 END)) AS discounted_sales_usd,
       ROUND(SUM(CASE WHEN discount > 0 THEN gross_usd ELSE 0 END) / SUM(gross_usd) * 100, 2) AS discounted_sales_pct,
       ROUND(SUM(discount > 0) / COUNT(*) * 100, 2) AS discounted_lines_pct
FROM sales_detail
WHERE transaction_type = 'Sale'
  AND MONTH(sale_dt) = 12
  AND YEAR(sale_dt) IN (2023, 2024)
GROUP BY YEAR(sale_dt);


/* ---------------------------------------------------------------------
   Q3. DISCOUNT DEPTH AND MARGIN
   For each discount depth: sale lines, units, gross sales, gross margin %.
   Also how much margin is given up with each extra step of discount.
   --------------------------------------------------------------------- */
WITH depth AS (
  SELECT discount,
         COUNT(*)        AS sale_lines,
         SUM(units_sold) AS units,
         SUM(gross_usd)  AS gross,
         SUM(cogs_usd)   AS cogs
  FROM sales_detail
  WHERE transaction_type = 'Sale'
  GROUP BY discount
)
SELECT discount AS discount_depth,
       sale_lines,
       units,
       ROUND(gross) AS gross_sales_usd,
       ROUND((gross - cogs) / gross * 100, 2) AS gross_margin_pct,
       ROUND((gross - cogs) / gross * 100
             - LAG((gross - cogs) / gross * 100) OVER (ORDER BY discount), 2) AS margin_change_vs_previous_step
FROM depth
ORDER BY discount;


/* ---------------------------------------------------------------------
   Q4. CAMPAIGN PERFORMANCE
   A campaign = one row of discounts.csv. A sale belongs to it when the
   date is between Start and End and Category / Sub Category match
   (or the campaign is store wide). For every 2023 and 2024 campaign:
   units, gross sales and gross margin %, compared with the same number
   of days just before the campaign started.
   NOTE: the data starts on 1 Jan 2023, so campaigns that start in the first
   weeks of 2023 have no full 'before' period. Their 'before' columns are NULL
   on purpose (a half empty before period would give a wrong comparison).
   --------------------------------------------------------------------- */
WITH camp AS (
  SELECT discount_id, description, discount, category, sub_category,
         start_date, end_date,
         DATEDIFF(end_date, start_date) + 1 AS days_len
  FROM discounts
  WHERE YEAR(start_date) IN (2023, 2024)
),
during_c AS (
  SELECT c.discount_id,
         SUM(s.units_sold) AS units, SUM(s.gross_usd) AS gross, SUM(s.cogs_usd) AS cogs
  FROM camp c
  JOIN sales_detail s
    ON s.transaction_type = 'Sale'
   AND s.sale_dt >= c.start_date
   AND s.sale_dt <  DATE_ADD(c.end_date, INTERVAL 1 DAY)
   AND (c.category IS NULL     OR s.category     = c.category)
   AND (c.sub_category IS NULL OR s.sub_category = c.sub_category)
  GROUP BY c.discount_id
),
before_c AS (
  SELECT c.discount_id,
         SUM(s.units_sold) AS units, SUM(s.gross_usd) AS gross, SUM(s.cogs_usd) AS cogs
  FROM camp c
  JOIN sales_detail s
    ON s.transaction_type = 'Sale'
   AND s.sale_dt >= DATE_SUB(c.start_date, INTERVAL c.days_len DAY)
   AND s.sale_dt <  c.start_date
   AND (c.category IS NULL     OR s.category     = c.category)
   AND (c.sub_category IS NULL OR s.sub_category = c.sub_category)
  WHERE DATE_SUB(c.start_date, INTERVAL c.days_len DAY) >= '2023-01-01'
  GROUP BY c.discount_id
)
SELECT c.discount_id, c.description, c.discount AS discount_depth,
       COALESCE(c.category, 'All (store wide)')     AS category,
       COALESCE(c.sub_category, 'All (store wide)') AS sub_category,
       c.start_date, c.end_date, c.days_len,
       d.units                                        AS units_during,
       ROUND(d.gross)                                 AS gross_sales_during,
       ROUND((d.gross - d.cogs) / d.gross * 100, 2)   AS gm_pct_during,
       b.units                                        AS units_before,
       ROUND(b.gross)                                 AS gross_sales_before,
       ROUND((b.gross - b.cogs) / b.gross * 100, 2)   AS gm_pct_before,
       ROUND((d.units / b.units - 1) * 100, 1)        AS units_change_pct,
       ROUND((d.gross / b.gross - 1) * 100, 1)        AS sales_change_pct,
       ROUND((d.gross - d.cogs) / d.gross * 100
           - (b.gross - b.cogs) / b.gross * 100, 2)   AS gm_change_pts
FROM camp c
LEFT JOIN during_c d ON d.discount_id = c.discount_id
LEFT JOIN before_c b ON b.discount_id = c.discount_id
ORDER BY c.start_date, c.category, c.sub_category;


/* ---------------------------------------------------------------------
   Q5. CATEGORY AND PRODUCT PERFORMANCE
   Net sales, units, gross margin % and share of net sales by Category and
   Sub Category. Then top 5 products by net sales in each Category with
   ROW_NUMBER and the English description.
   --------------------------------------------------------------------- */
-- Q5a: by category
SELECT category,
       ROUND(SUM(net_usd))   AS net_sales_usd,
       SUM(units_sold)       AS units_sold,
       ROUND((SUM(gross_usd) - SUM(cogs_usd)) / SUM(gross_usd) * 100, 2) AS gross_margin_pct,
       ROUND(SUM(net_usd) / SUM(SUM(net_usd)) OVER () * 100, 2)          AS share_of_net_sales_pct
FROM sales_detail
GROUP BY category
ORDER BY net_sales_usd DESC;

-- Q5b: by category and sub category
SELECT category, sub_category,
       ROUND(SUM(net_usd))   AS net_sales_usd,
       SUM(units_sold)       AS units_sold,
       ROUND((SUM(gross_usd) - SUM(cogs_usd)) / SUM(gross_usd) * 100, 2) AS gross_margin_pct,
       ROUND(SUM(net_usd) / SUM(SUM(net_usd)) OVER () * 100, 2)          AS share_of_net_sales_pct
FROM sales_detail
GROUP BY category, sub_category
ORDER BY net_sales_usd DESC;

-- Q5c: top 5 products in each category
WITH prod AS (
  SELECT category, product_id, description_en, SUM(net_usd) AS net_sales
  FROM sales_detail
  GROUP BY category, product_id, description_en
),
ranked AS (
  SELECT category, product_id, description_en, net_sales,
         ROW_NUMBER() OVER (PARTITION BY category ORDER BY net_sales DESC) AS rn
  FROM prod
)
SELECT category, rn AS rank_no, product_id,
       description_en AS product_name,
       ROUND(net_sales) AS net_sales_usd
FROM ranked
WHERE rn <= 5
ORDER BY category, rn;


/* ---------------------------------------------------------------------
   Q6. RETURNS
   Return rate (units and value) by Category, Sub Category, country and the
   discount depth of the original sale. A return is linked to its sale by
   invoice number (RET- becomes INV-) and Product ID. Average days to
   return. Are discounted items returned more often?
   NOTE: 2,141 return lines (0.6%) are dated 732 to 807 days BEFORE their sale
   (Q6f). That is a data problem, so the average days to return only uses
   returns with 0 or more days. Return counts and return rates still use all
   linked returns.
   --------------------------------------------------------------------- */
-- Q6a: by category and sub category
SELECT category, sub_category,
       SUM(units_sold)     AS units_sold,
       SUM(units_returned) AS units_returned,
       ROUND(SUM(units_returned) / SUM(units_sold) * 100, 2) AS return_rate_units_pct,
       ROUND(SUM(refund_usd) / SUM(gross_usd) * 100, 2)      AS return_rate_value_pct
FROM sales_detail
GROUP BY category, sub_category
ORDER BY return_rate_units_pct DESC;

-- Q6b: by country
SELECT country_en AS country,
       SUM(units_sold)     AS units_sold,
       SUM(units_returned) AS units_returned,
       ROUND(SUM(units_returned) / SUM(units_sold) * 100, 2) AS return_rate_units_pct,
       ROUND(SUM(refund_usd) / SUM(gross_usd) * 100, 2)      AS return_rate_value_pct
FROM sales_detail
GROUP BY country_en
ORDER BY return_rate_units_pct DESC;

-- Q6c: by discount depth of the ORIGINAL sale + average days to return
WITH sold AS (
  SELECT discount, SUM(units_sold) AS units_sold, SUM(gross_usd) AS gross
  FROM sales_detail
  WHERE transaction_type = 'Sale'
  GROUP BY discount
),
ret AS (
  SELECT sr.discount,
         SUM(r.units_returned) AS units_returned,
         SUM(r.refund_usd)     AS refunds,
         AVG(CASE WHEN DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) >= 0 THEN DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) END) AS avg_days_to_return
  FROM sales_detail r
  JOIN sale_ref sr
    ON sr.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
   AND sr.product_id = r.product_id
  WHERE r.transaction_type = 'Return'
  GROUP BY sr.discount
)
SELECT s.discount AS discount_depth,
       s.units_sold,
       r.units_returned,
       ROUND(r.units_returned / s.units_sold * 100, 2) AS return_rate_units_pct,
       ROUND(r.refunds / s.gross * 100, 2)             AS return_rate_value_pct,
       ROUND(r.avg_days_to_return, 1)                  AS avg_days_to_return
FROM sold s
LEFT JOIN ret r ON r.discount = s.discount
ORDER BY s.discount;

-- Q6d: full price vs discounted items (answers "are discounted items returned more often?")
WITH sold AS (
  SELECT CASE WHEN discount > 0 THEN 'Discounted' ELSE 'Full price' END AS price_type,
         SUM(units_sold) AS units_sold, SUM(gross_usd) AS gross
  FROM sales_detail
  WHERE transaction_type = 'Sale'
  GROUP BY CASE WHEN discount > 0 THEN 'Discounted' ELSE 'Full price' END
),
ret AS (
  SELECT CASE WHEN sr.discount > 0 THEN 'Discounted' ELSE 'Full price' END AS price_type,
         SUM(r.units_returned) AS units_returned, SUM(r.refund_usd) AS refunds,
         AVG(CASE WHEN DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) >= 0 THEN DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) END) AS avg_days
  FROM sales_detail r
  JOIN sale_ref sr
    ON sr.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
   AND sr.product_id = r.product_id
  WHERE r.transaction_type = 'Return'
  GROUP BY CASE WHEN sr.discount > 0 THEN 'Discounted' ELSE 'Full price' END
)
SELECT s.price_type, s.units_sold, r.units_returned,
       ROUND(r.units_returned / s.units_sold * 100, 2) AS return_rate_units_pct,
       ROUND(r.refunds / s.gross * 100, 2)             AS return_rate_value_pct,
       ROUND(r.avg_days, 1)                            AS avg_days_to_return
FROM sold s
JOIN ret r ON r.price_type = s.price_type;

-- Q6e: average days to return by category
SELECT r.category,
       COUNT(*) AS linked_return_lines,
       ROUND(AVG(CASE WHEN DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) >= 0 THEN DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) END), 1) AS avg_days_to_return
FROM sales_detail r
JOIN sale_ref sr
  ON sr.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
 AND sr.product_id = r.product_id
WHERE r.transaction_type = 'Return'
GROUP BY r.category
ORDER BY avg_days_to_return;


-- Q6f: CHECK of days to return. Some averages above came out NEGATIVE
-- (return date earlier than the sale date), so I look at how the days are spread.
SELECT CASE WHEN d < -365 THEN '1) less than -365'
            WHEN d < -30  THEN '2) -365 to -31'
            WHEN d < 0    THEN '3) -30 to -1'
            WHEN d = 0    THEN '4) same day'
            WHEN d <= 7   THEN '5) 1 to 7'
            WHEN d <= 30  THEN '6) 8 to 30'
            WHEN d <= 90  THEN '7) 31 to 90'
            ELSE '8) more than 90' END AS days_to_return_bucket,
       COUNT(*) AS return_lines,
       MIN(d)   AS min_days,
       MAX(d)   AS max_days
FROM (
  SELECT DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) AS d
  FROM sales_detail r
  JOIN sale_ref sr
    ON sr.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
   AND sr.product_id = r.product_id
  WHERE r.transaction_type = 'Return'
) x
GROUP BY 1
ORDER BY 1;

-- Q6g: 10 examples of returns dated before their sale
SELECT r.invoice_id AS return_invoice, r.product_id,
       r.sale_dt AS return_date, sr.sale_dt AS original_sale_date,
       DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) AS days_to_return
FROM sales_detail r
JOIN sale_ref sr
  ON sr.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
 AND sr.product_id = r.product_id
WHERE r.transaction_type = 'Return'
  AND DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) < -30
LIMIT 10;


-- Q6h: average days to return, valid returns only (0 days or more), one table
WITH linked AS (
  SELECT r.category, sr.discount,
         DATEDIFF(DATE(r.sale_dt), DATE(sr.sale_dt)) AS d
  FROM sales_detail r
  JOIN sale_ref sr
    ON sr.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
   AND sr.product_id = r.product_id
  WHERE r.transaction_type = 'Return'
)
SELECT 'All' AS split_by, 'All returns' AS grp, COUNT(*) AS return_lines, ROUND(AVG(d), 2) AS avg_days_to_return
FROM linked WHERE d >= 0
UNION ALL
SELECT 'Price type', CASE WHEN discount > 0 THEN 'Discounted' ELSE 'Full price' END, COUNT(*), ROUND(AVG(d), 2)
FROM linked WHERE d >= 0
GROUP BY CASE WHEN discount > 0 THEN 'Discounted' ELSE 'Full price' END
UNION ALL
SELECT 'Discount depth', CAST(discount AS CHAR), COUNT(*), ROUND(AVG(d), 2)
FROM linked WHERE d >= 0
GROUP BY discount
UNION ALL
SELECT 'Category', category, COUNT(*), ROUND(AVG(d), 2)
FROM linked WHERE d >= 0
GROUP BY category;


/* ---------------------------------------------------------------------
   Q7. CUSTOMER PURCHASE BEHAVIOUR
   Active customers, repeat customers, repeat rate, average sale invoices
   and average spend per active customer, and number and % of registered
   customers who never bought. Overall, by country and by gender.
   --------------------------------------------------------------------- */
WITH base AS (
  SELECT ce.customer_id, ce.country_en, ce.gender,
         cs.sale_invoices, cs.gross_usd
  FROM customers_en ce
  LEFT JOIN customer_summary cs ON cs.customer_id = ce.customer_id
)
SELECT 'All' AS split_by, 'All customers' AS grp,
       COUNT(*)                                        AS registered_customers,
       COUNT(sale_invoices)                            AS active_customers,
       SUM(sale_invoices >= 2)                         AS repeat_customers,
       ROUND(SUM(sale_invoices >= 2) / COUNT(sale_invoices) * 100, 2) AS repeat_rate_pct,
       ROUND(AVG(sale_invoices), 2)                    AS avg_sale_invoices,
       ROUND(AVG(gross_usd), 2)                        AS avg_spend_usd,
       COUNT(*) - COUNT(sale_invoices)                 AS never_bought,
       ROUND((COUNT(*) - COUNT(sale_invoices)) / COUNT(*) * 100, 2) AS never_bought_pct
FROM base
UNION ALL
SELECT 'Country', country_en,
       COUNT(*), COUNT(sale_invoices), SUM(sale_invoices >= 2),
       ROUND(SUM(sale_invoices >= 2) / COUNT(sale_invoices) * 100, 2),
       ROUND(AVG(sale_invoices), 2), ROUND(AVG(gross_usd), 2),
       COUNT(*) - COUNT(sale_invoices),
       ROUND((COUNT(*) - COUNT(sale_invoices)) / COUNT(*) * 100, 2)
FROM base
GROUP BY country_en
UNION ALL
SELECT 'Gender', gender,
       COUNT(*), COUNT(sale_invoices), SUM(sale_invoices >= 2),
       ROUND(SUM(sale_invoices >= 2) / COUNT(sale_invoices) * 100, 2),
       ROUND(AVG(sale_invoices), 2), ROUND(AVG(gross_usd), 2),
       COUNT(*) - COUNT(sale_invoices),
       ROUND((COUNT(*) - COUNT(sale_invoices)) / COUNT(*) * 100, 2)
FROM base
GROUP BY gender;


/* ---------------------------------------------------------------------
   Q8. RFM SEGMENTATION
   As of 18 Mar 2025. Recency = days since last sale, Frequency = number
   of sale invoices, Monetary = gross sales. Each scored 1 to 5 with NTILE(5)
   (5 is best, so recency is ordered from oldest to newest).
   Segments are made from the R, F and M scores.
   Many customers have the same recency / frequency, so NTILE has to split ties.
   I added customer_id as a tie breaker so the result is the same every time.
   --------------------------------------------------------------------- */
WITH rfm AS (
  SELECT customer_id,
         DATEDIFF('2025-03-18', DATE(last_sale)) AS recency_days,
         sale_invoices AS frequency,
         gross_usd     AS monetary,
         net_usd
  FROM customer_summary
),
scored AS (
  SELECT customer_id, recency_days, frequency, monetary, net_usd,
         NTILE(5) OVER (ORDER BY recency_days DESC, customer_id) AS r_score,
         NTILE(5) OVER (ORDER BY frequency, customer_id)         AS f_score,
         NTILE(5) OVER (ORDER BY monetary, customer_id)          AS m_score
  FROM rfm
),
seg AS (
  SELECT *,
         CASE WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
              WHEN r_score >= 3 AND f_score >= 3                  THEN 'Loyal'
              WHEN r_score <= 2 AND f_score >= 3                  THEN 'At Risk'
              WHEN r_score <= 2 AND f_score <= 2                  THEN 'Lost'
              ELSE 'Promising' END AS segment
  FROM scored
)
SELECT segment,
       COUNT(*) AS customers,
       ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)      AS pct_of_customers,
       ROUND(AVG(recency_days))                              AS avg_recency_days,
       ROUND(AVG(frequency), 2)                              AS avg_frequency,
       ROUND(AVG(monetary), 2)                               AS avg_monetary_usd,
       ROUND(SUM(net_usd))                                   AS net_sales_usd,
       ROUND(SUM(net_usd) / SUM(SUM(net_usd)) OVER () * 100, 2) AS pct_of_net_sales
FROM seg
GROUP BY segment
ORDER BY net_sales_usd DESC;


/* ---------------------------------------------------------------------
   Q9. COHORT RETENTION
   Cohort = quarter of the first purchase. Retention = % of the cohort that
   buys again in each later quarter (Q+1 means one quarter after the first
   purchase).
   Why is the 2023 Q1 cohort so big? The data starts on 1 Jan 2023, so
   every customer who bought in Q1 2023 shows up as a "first purchase",
   including old customers who were already buying before 2023.
   Also 2025 Q1 is a partial quarter (only until 18 March).
   --------------------------------------------------------------------- */
WITH first_q AS (
  SELECT customer_id, MIN(qn) AS cohort_qn
  FROM customer_quarters
  GROUP BY customer_id
),
cohort_size AS (
  SELECT cohort_qn, COUNT(*) AS size
  FROM first_q
  GROUP BY cohort_qn
),
act AS (
  SELECT f.cohort_qn, c.qn - f.cohort_qn AS q_since, COUNT(*) AS active
  FROM first_q f
  JOIN customer_quarters c ON c.customer_id = f.customer_id
  WHERE c.qn > f.cohort_qn
  GROUP BY f.cohort_qn, c.qn - f.cohort_qn
)
SELECT CONCAT(FLOOR((s.cohort_qn - 1) / 4), '-Q', s.cohort_qn - FLOOR((s.cohort_qn - 1) / 4) * 4) AS cohort,
       s.size AS cohort_size,
       ROUND(SUM(CASE WHEN a.q_since = 1 THEN a.active END) / s.size * 100, 2) AS q_plus_1,
       ROUND(SUM(CASE WHEN a.q_since = 2 THEN a.active END) / s.size * 100, 2) AS q_plus_2,
       ROUND(SUM(CASE WHEN a.q_since = 3 THEN a.active END) / s.size * 100, 2) AS q_plus_3,
       ROUND(SUM(CASE WHEN a.q_since = 4 THEN a.active END) / s.size * 100, 2) AS q_plus_4,
       ROUND(SUM(CASE WHEN a.q_since = 5 THEN a.active END) / s.size * 100, 2) AS q_plus_5,
       ROUND(SUM(CASE WHEN a.q_since = 6 THEN a.active END) / s.size * 100, 2) AS q_plus_6,
       ROUND(SUM(CASE WHEN a.q_since = 7 THEN a.active END) / s.size * 100, 2) AS q_plus_7,
       ROUND(SUM(CASE WHEN a.q_since = 8 THEN a.active END) / s.size * 100, 2) AS q_plus_8
FROM cohort_size s
LEFT JOIN act a ON a.cohort_qn = s.cohort_qn
GROUP BY s.cohort_qn, s.size
ORDER BY s.cohort_qn;


/* ---------------------------------------------------------------------
   Q10. SHOPPING PATTERNS AND STAFF PRODUCTIVITY
   Net sales by day of week and by hour, payment method mix by country,
   each Sales Associate ranked inside their store (DENSE_RANK), and store
   staff count in stores.csv vs employees.csv.
   --------------------------------------------------------------------- */
-- Q10a: net sales by day of week (1 = Sunday ... 7 = Saturday)
SELECT DAYOFWEEK(sale_dt) AS day_no, DAYNAME(sale_dt) AS day_name,
       ROUND(SUM(net_usd)) AS net_sales_usd,
       ROUND(SUM(net_usd) / SUM(SUM(net_usd)) OVER () * 100, 2) AS pct_of_net_sales
FROM sales_detail
GROUP BY DAYOFWEEK(sale_dt), DAYNAME(sale_dt)
ORDER BY day_no;

-- Q10b: sales by hour of the day
-- NOTE: return rows only have a date (time is 00:00:00), so all refunds land in hour 0
-- and make net sales negative there. So the hour pattern is read from SALE lines
-- (gross sales). The refunds_usd column shows the refunds that sit in hour 0.
SELECT HOUR(sale_dt) AS hour_of_day,
       ROUND(SUM(gross_usd))  AS gross_sales_usd,
       ROUND(SUM(refund_usd)) AS refunds_usd,
       ROUND(SUM(net_usd))    AS net_sales_usd,
       ROUND(SUM(gross_usd) / SUM(SUM(gross_usd)) OVER () * 100, 2) AS pct_of_gross_sales
FROM sales_detail
GROUP BY HOUR(sale_dt)
ORDER BY hour_of_day;

-- Q10c: payment method mix by country (share of sale invoices)
SELECT country_en AS country, payment_method,
       COUNT(DISTINCT invoice_id) AS sale_invoices,
       ROUND(COUNT(DISTINCT invoice_id)
             / SUM(COUNT(DISTINCT invoice_id)) OVER (PARTITION BY country_en) * 100, 2) AS pct_of_country_invoices
FROM sales_detail
WHERE transaction_type = 'Sale'
GROUP BY country_en, payment_method
ORDER BY country_en, sale_invoices DESC;

-- Q10d: each Sales Associate: net sales, invoices, basket value, rank in store
WITH assoc AS (
  SELECT e.employee_id, e.name AS associate, e.store_id,
         st.store_name_en, st.country_en,
         SUM(sd.net_usd)   AS net_sales,
         SUM(sd.gross_usd) AS gross_sales,
         COUNT(DISTINCT CASE WHEN sd.transaction_type = 'Sale' THEN sd.invoice_id END) AS sale_invoices
  FROM employees e
  JOIN stores_en st ON st.store_id = e.store_id
  JOIN sales_detail sd ON sd.employee_id = e.employee_id
  WHERE e.position = 'Sales Associate'
  GROUP BY e.employee_id, e.name, e.store_id, st.store_name_en, st.country_en
)
SELECT country_en AS country, store_name_en AS store, employee_id, associate,
       ROUND(net_sales) AS net_sales_usd,
       sale_invoices,
       ROUND(gross_sales / sale_invoices, 2) AS basket_value_usd,
       DENSE_RANK() OVER (PARTITION BY store_id ORDER BY net_sales DESC) AS rank_in_store
FROM assoc
ORDER BY store_id, rank_in_store;

-- Q10e: staff count in stores.csv vs employees.csv
SELECT s.store_id, s.country_en AS country, s.store_name_en AS store,
       s.number_of_employees AS staff_in_stores_csv,
       COUNT(e.employee_id)  AS staff_in_employees_csv,
       COUNT(e.employee_id) - s.number_of_employees AS difference
FROM stores_en s
LEFT JOIN employees e ON e.store_id = s.store_id
GROUP BY s.store_id, s.country_en, s.store_name_en, s.number_of_employees
ORDER BY difference DESC, s.store_id;

-- Q10f: total staff in the two files (expected 299 vs 404)
SELECT (SELECT SUM(number_of_employees) FROM stores) AS total_in_stores_csv,
       (SELECT COUNT(*) FROM employees)               AS total_in_employees_csv;

-- END OF FILE
