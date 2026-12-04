-- G. Check data types
DESCRIBE orders;
SELECT * FROM orders;
-- To convert to DATETIME: order_purchase_timestamp / order_approved_at / order_delivered_carrier_date / order_delivered_customer_date / order_estimated_delivery_date
-- Type conversion
DROP TABLE IF EXISTS orders_clean;
CREATE TABLE orders_clean AS
SELECT
    order_id,
    customer_id,
    order_status,
    CAST(NULLIF(order_purchase_timestamp, '') AS DATETIME) AS order_purchase_timestamp,
    CAST(NULLIF(order_approved_at, '') AS DATETIME) AS order_approved_at,
    CAST(NULLIF(order_delivered_carrier_date, '') AS DATETIME) AS order_delivered_carrier_date,
    CAST(NULLIF(order_delivered_customer_date, '') AS DATETIME) AS order_delivered_customer_date,
    CAST(NULLIF(order_estimated_delivery_date, '') AS DATETIME) AS order_estimated_delivery_date
FROM orders;
SELECT COUNT(*) FROM orders_clean;
SELECT COUNT(*) FROM orders;


DESCRIBE order_items;
SELECT * FROM order_items;
-- To convert to DATETIME: shipping_limit_date
-- To convert to numbers: order_item_id (integer) / price / freight_value
-- Type conversion
DROP TABLE IF EXISTS order_items_clean;
CREATE TABLE order_items_clean AS
SELECT
    order_id,
    CAST(NULLIF(order_item_id, '') AS SIGNED) AS order_item_id,
    product_id,
    seller_id,
    CAST(NULLIF(shipping_limit_date, '') AS DATETIME) AS shipping_limit_date,
    CAST(NULLIF(price, '') AS DECIMAL(10,2)	) AS price,
    CAST(NULLIF(freight_value, '') AS DECIMAL(10,2)	) AS freight_value
FROM order_items;
SELECT * FROM order_items_clean;
SELECT COUNT(*) FROM order_items_clean;
SELECT COUNT(*) FROM order_items;

DESCRIBE payments;
SELECT * FROM payments;
-- To convert to DATETIME: none
-- To convert to numbers: payment_sequential (integer) / payment_installments (integer) / payment_value
DROP TABLE IF EXISTS payments_clean;
CREATE TABLE payments_clean AS
SELECT
    order_id,
    CAST(NULLIF(payment_sequential, '') AS SIGNED) AS payment_sequential,
    payment_type,
    CAST(NULLIF(payment_installments, '') AS SIGNED) AS payment_installments,
    CAST(NULLIF(payment_value, '') AS DECIMAL(10,2)	) AS payment_value
FROM payments;
SELECT * FROM payments_clean;
SELECT COUNT(*) FROM payments_clean;
SELECT COUNT(*) FROM payments;

DESCRIBE reviews;
SELECT * FROM reviews;
-- To convert to DATETIME: review_creation_date / review_answer_timestamp
-- To convert to numbers: review_score (integer)
DROP TABLE IF EXISTS reviews_clean;
CREATE TABLE reviews_clean AS
SELECT
    review_id,
    order_id,
    CAST(NULLIF(review_score, '') AS SIGNED) AS review_score,
    review_comment_title,
    review_comment_message,
    CAST(NULLIF(review_creation_date, '') AS DATETIME) AS review_creation_date,
    CAST(NULLIF(review_answer_timestamp, '') AS DATETIME) AS review_answer_timestamp
FROM reviews;
SELECT * FROM reviews_clean;
SELECT COUNT(*) FROM reviews_clean;
SELECT COUNT(*) FROM reviews;

-- Create indexes to speed up queries that join customers (e.g. Q2)
-- ID columns are TEXT, so an index length is required (all Olist IDs are 32 characters)
-- The two customers indexes only need to be created once; re-running gives "Duplicate key name", which can be ignored
CREATE INDEX idx_orders_clean_customer ON orders_clean (customer_id(32));
CREATE INDEX idx_customers_id ON customers (customer_id(32));
CREATE INDEX idx_customers_unique ON customers (customer_unique_id(32));
