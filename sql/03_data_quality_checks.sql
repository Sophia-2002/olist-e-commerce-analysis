-- H. Orders per month (check whether the first and last months are incomplete)
SELECT DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
       COUNT(*) AS n_orders
FROM orders_clean
GROUP BY order_month
ORDER BY order_month;
-- 2016-11 is missing

-- Check I: referential integrity between tables (find orphan records)

-- I-1 orders → order_items: are there orders without items? 775
SELECT COUNT(*) AS orders_without_items
FROM orders_clean AS o
LEFT JOIN order_items_clean AS oi ON o.order_id = oi.order_id
WHERE oi.order_id IS NULL;
-- I-1 check
SELECT o.order_status, COUNT(*) AS n
FROM orders_clean AS o
LEFT JOIN order_items_clean AS oi ON o.order_id = oi.order_id
WHERE oi.order_id IS NULL
GROUP BY o.order_status
ORDER BY n DESC;
-- Mostly unavailable (603), then canceled (164), created (5), invoiced (2), shipped (1)

-- I-2 orders → payments: are there orders without a payment record? (1)
SELECT COUNT(*) AS orders_without_payments
FROM orders_clean AS o
LEFT JOIN payments_clean AS p ON o.order_id = p.order_id
WHERE p.order_id IS NULL;

-- I-3 orders → reviews: are there orders without a review? 768
SELECT COUNT(*) AS orders_without_reviews
FROM orders_clean AS o
LEFT JOIN reviews_clean AS r ON o.order_id = r.order_id
WHERE r.order_id IS NULL;

-- I-4 orders → customers: are there orders with no matching customer? 0
SELECT COUNT(*) AS orders_without_customers
FROM orders_clean AS o
LEFT JOIN customers AS c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- I-5 order_items → products: are there items with no matching product? 0
SELECT COUNT(*) AS items_without_products
FROM order_items_clean AS oi
LEFT JOIN products AS pr ON oi.product_id = pr.product_id
WHERE pr.product_id IS NULL;

-- I-6 order_items → sellers: are there items with no matching seller? 0
SELECT COUNT(*) AS items_without_sellers
FROM order_items_clean AS oi
LEFT JOIN sellers AS s ON oi.seller_id = s.seller_id
WHERE s.seller_id IS NULL;

-- I-7 products → category_translation: are there categories without an English translation?
--     Counted separately: "no category at all" (610) and "has a category but no translation" (13)
SELECT
    SUM(pr.product_category_name IS NULL OR pr.product_category_name = '') AS no_category,
    SUM(pr.product_category_name <> '' AND ct.product_category_name IS NULL) AS no_translation
FROM products AS pr
LEFT JOIN category_translation AS ct
       ON pr.product_category_name = ct.product_category_name;
-- I-7 check: list the categories that have no English translation
SELECT DISTINCT pr.product_category_name
FROM products AS pr
LEFT JOIN category_translation AS ct
       ON pr.product_category_name = ct.product_category_name
WHERE pr.product_category_name <> ''
  AND ct.product_category_name IS NULL;
-- I-7 Categories without an English translation
-- Finding: pc_gamer, portateis_cozinha_e_preparadores_de_alimentos (13 products in total)
-- I-7 solution
DELETE FROM category_translation
WHERE product_category_name IN ('pc_gamer', 'portateis_cozinha_e_preparadores_de_alimentos');
INSERT INTO category_translation (product_category_name, product_category_name_english)
VALUES ('pc_gamer', 'pc_gamer'),
       ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers');

-- Check I: referential integrity
-- Findings:
--   orders→customers / items→products / items→sellers: all 0, fully matched
--   775 orders have no item records (mostly unavailable / canceled)
--   768 orders have no review; 1 order has no payment record
--   products: 610 with no category, 13 with a category but no English translation
-- Decisions:
--   Q3 score analysis uses only orders that have a review
--   Category analysis: no category → 'unknown'; no translation → keep the Portuguese name

-- Check J: sanity checks

-- J-1 price <= 0
SELECT COUNT(*) AS bad_price
FROM order_items_clean
WHERE price <= 0; -- pass

-- J-2 freight < 0 (freight can be 0 for free shipping)
SELECT COUNT(*) AS bad_freight
FROM order_items_clean
WHERE freight_value < 0; -- pass

-- J-3 payment amount <= 0
SELECT COUNT(*) AS bad_payment
FROM payments_clean
WHERE payment_value <= 0; -- there are 9
-- J-3 check
SELECT * FROM payments_clean WHERE payment_value <= 0;
-- Payment type is mostly voucher, some not_defined

-- J-4 review score outside 1–5
SELECT COUNT(*) AS bad_score
FROM reviews_clean
WHERE review_score NOT BETWEEN 1 AND 5; -- pass

-- J-5 delivered before purchase
SELECT COUNT(*) AS delivered_before_purchase
FROM orders_clean
WHERE order_delivered_customer_date < order_purchase_timestamp; -- pass

-- J-6 handed to carrier before purchase
SELECT COUNT(*) AS carrier_before_purchase
FROM orders_clean
WHERE order_delivered_carrier_date < order_purchase_timestamp; -- 166
SELECT * FROM orders_clean WHERE order_delivered_carrier_date < order_purchase_timestamp;

-- J-7 delivered before handed to carrier
SELECT COUNT(*) AS delivered_before_carrier
FROM orders_clean
WHERE order_delivered_customer_date < order_delivered_carrier_date; -- 23

-- Check J: sanity checks
-- Findings:
--   Price, freight and review scores are all valid (0 anomalies)
--   9 payments ≤ 0 (type: voucher or not_defined); no impact on revenue, kept
--   166 orders shipped before purchase, 23 delivered before shipping → timestamp errors
-- Decisions:
--   Exclude these orders from the delivery analysis (Q3) and the funnel analysis (Q5)
--   Revenue analysis is unaffected; these orders are kept
