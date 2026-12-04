
-- A. Row counts for each table
SELECT 'orders' AS tbl, COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items -- UNION aligns columns by position, not by name
UNION ALL SELECT 'customers',   COUNT(*) FROM customers -- so only the first SELECT needs AS tbl;
UNION ALL SELECT 'payments',    COUNT(*) FROM payments -- the following SELECTs don't need the alias
UNION ALL SELECT 'reviews',     COUNT(*) FROM reviews
UNION ALL SELECT 'products',    COUNT(*) FROM products
UNION ALL SELECT 'sellers',     COUNT(*) FROM sellers
UNION ALL SELECT 'geolocation', COUNT(*) FROM geolocation
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;

-- B. Identify the primary key of each table
DESCRIBE order_items; -- check data types and whether NULLs are allowed
SELECT * FROM order_items LIMIT 10;
-- Is the key unique? (the two numbers should be equal) — orders
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_orders FROM orders;
-- order_id is the primary key of orders
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_orders FROM order_items;
-- One order can contain several items, so total_rows > unique_orders
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT order_id, order_item_id) AS unique_orders FROM order_items;
-- Now total_rows = COUNT(DISTINCT order_id, order_item_id)
-- order_items
-- One row = one item within an order
-- Primary key: (order_id, order_item_id)
-- Check: COUNT(*) = COUNT(DISTINCT order_id, order_item_id) = 112,650
-- Note: order_id alone is not unique (an order can contain multiple items);
--       watch for row inflation when joining to orders

-- Is the key unique? (the two numbers should be equal) — reviews
SELECT * FROM reviews LIMIT 10;
SELECT COUNT(*) AS total_count, COUNT(DISTINCT order_id) FROM reviews;
-- Some orders have multiple reviews — customers may have edited or added a review later
SELECT COUNT(*) AS total_count, COUNT(DISTINCT review_id) FROM reviews;
-- The same review can be linked to multiple orders
SELECT COUNT(*) AS total_count, COUNT(DISTINCT review_id, order_id) FROM reviews;
-- Now total_rows = COUNT(DISTINCT review_id, order_id)

-- reviews
-- One row = one review linked to one order
-- Primary key: (review_id, order_id)
-- Check: neither review_id nor order_id is unique on its own; the combination = COUNT(*)
-- Note: one review can map to several orders; one order can have several reviews
--       → when analysing scores, keep one review per order (ROW_NUMBER)

-- Check payments
DESCRIBE payments;
SELECT * FROM payments LIMIT 10;
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT order_id) AS unique_orders
FROM payments;

-- Find orders with more than one payment record
SELECT order_id,
       COUNT(*) AS n_payments
FROM payments
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY n_payments DESC
LIMIT 10;
-- Inspect what the duplicated orders look like
SELECT *
FROM payments
WHERE order_id = 'fa65dad1b0e818e3ccc5cb0e39231352'
ORDER BY payment_sequential;

SELECT *
FROM payments
WHERE order_id = 'ccf804e764ed5650cd8759557269dc13'
ORDER BY payment_sequential;

SELECT *
FROM payments
WHERE order_id = '3c58bffb70dcf45f12bdf66a3c215905'
ORDER BY payment_sequential;

-- payments
-- One row = one payment within an order (an order can mix payment methods / several vouchers)
-- Primary key: (order_id, payment_sequential)
-- Check: order_id alone is not unique; COUNT(DISTINCT order_id, payment_sequential) = COUNT(*)
-- Note: instalments are stored in payment_installments and do not create extra rows
--       To get the order amount, SUM(payment_value) GROUP BY order_id first

-- Check customers

SELECT *
FROM customers;
SELECT COUNT(DISTINCT customer_id)        AS customer_ids,
       COUNT(DISTINCT customer_unique_id) AS real_customers
FROM customers; -- customer_ids > real_customers

-- customers
-- One row = the customer record for one order (not one person)
-- Primary key: customer_id
-- Check: COUNT(*) = COUNT(DISTINCT customer_id)
-- Note: customer_unique_id identifies the actual customer;
--       a new customer_id is created every time the same person places an order
--       → retention / repeat-purchase analysis must use customer_unique_id
SELECT 'products' AS tbl,
       COUNT(*) AS total_rows,
       COUNT(DISTINCT product_id) AS unique_keys
FROM products
UNION ALL
SELECT 'sellers',
       COUNT(*),
       COUNT(DISTINCT seller_id)
FROM sellers
UNION ALL
SELECT 'category_translation',
       COUNT(*),
       COUNT(DISTINCT product_category_name)
FROM category_translation;
-- products / sellers / category_translation
-- Primary keys: product_id / seller_id / product_category_name
-- Check: COUNT(*) = COUNT(DISTINCT key) for all three tables
--       products 32,951 | sellers 3,095 | category_translation 71

SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT geolocation_zip_code_prefix) AS unique_zip
FROM geolocation;
-- geolocation
-- One row = one latitude/longitude pair within a zip code prefix
-- Primary key: none
-- Check: COUNT(*) = 1,000,163; DISTINCT zip_code_prefix = 19,015 (about 53 rows per prefix)
-- Note: to use it, aggregate by zip code first (e.g. average lat/long); not used in this analysis


-- D. Date range of the data
SELECT MIN(order_purchase_timestamp), MAX(order_purchase_timestamp) FROM orders;
-- 2016-09-04 21:15:19	2018-10-17 17:30:18

-- E. Order status distribution and share
SELECT order_status,
       COUNT(*) AS n,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM orders
GROUP BY order_status
ORDER BY n DESC;
-- E. Order status distribution
-- Finding: delivered = 97.02%; canceled + unavailable ≈ 1.24%
-- Decision: revenue and delivery analyses use delivered orders only; the funnel uses all orders


-- F. Missing values in timestamp columns (needed for the funnel analysis)
SELECT
  SUM(order_approved_at = '' OR order_approved_at IS NULL)                     AS no_approved,
  SUM(order_delivered_carrier_date = '' OR order_delivered_carrier_date IS NULL) AS no_carrier,
  SUM(order_delivered_customer_date = '' OR order_delivered_customer_date IS NULL) AS no_delivered
FROM orders;
-- F. Missing timestamps
-- Finding: 160 missing approved, 1,783 missing carrier, 2,965 missing delivered
--       Missing delivery dates (2,965) ≈ non-delivered orders (2,963); to be cross-checked

-- F2. Missing timestamps by order status
SELECT order_status,
       COUNT(*) AS n,
       SUM(order_approved_at IS NULL OR order_approved_at = '')                         AS no_approved,
       SUM(order_delivered_carrier_date IS NULL OR order_delivered_carrier_date = '')   AS no_carrier,
       SUM(order_delivered_customer_date IS NULL OR order_delivered_customer_date = '') AS no_delivered
FROM orders
GROUP BY order_status
ORDER BY n DESC;
-- F2. Cross-check of missing timestamps by order status
-- Findings:
--   Among delivered orders: 8 missing delivery date, 14 missing approval time, 2 missing carrier date
--   Among canceled orders: 6 have a delivery date
--   Missing values for other statuses are consistent with the process (step not reached yet)
-- Decisions:
--   Delivery analysis (Q3) uses only delivered orders with a delivery date (excludes 8)
--   Funnel analysis (Q5) excludes orders with illogical timestamps; documented in the README
