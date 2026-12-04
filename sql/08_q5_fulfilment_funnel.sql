-- Q5-1 Order fulfilment funnel
SELECT COUNT(*) AS step1_purchased,
       SUM(order_approved_at IS NOT NULL) AS step2_approved,
       SUM(order_approved_at IS NOT NULL
           AND order_delivered_carrier_date IS NOT NULL) AS step3_shipped,
       SUM(order_approved_at IS NOT NULL
           AND order_delivered_carrier_date IS NOT NULL
           AND order_delivered_customer_date IS NOT NULL) AS step4_delivered
FROM orders_clean
WHERE order_purchase_timestamp >= '2017-01-01'
  AND order_purchase_timestamp <  '2018-09-01';

-- Calculate conversion rates in SQL
WITH funnel AS (
    SELECT COUNT(*) AS step1_purchased,
       SUM(order_approved_at IS NOT NULL) AS step2_approved,
       SUM(order_approved_at IS NOT NULL
           AND order_delivered_carrier_date IS NOT NULL) AS step3_shipped,
       SUM(order_approved_at IS NOT NULL
           AND order_delivered_carrier_date IS NOT NULL
           AND order_delivered_customer_date IS NOT NULL) AS step4_delivered
FROM orders_clean
WHERE order_purchase_timestamp >= '2017-01-01'
  AND order_purchase_timestamp <  '2018-09-01'
)
SELECT step1_purchased,
       step2_approved,
       step3_shipped,
       step4_delivered,
       ROUND(step2_approved * 100.0 / step1_purchased, 2) AS conv_1_2,
       ROUND(step3_shipped * 100.0 / step2_approved, 2) AS conv_2_3,
       ROUND(step4_delivered * 100.0 / step3_shipped, 2) AS conv_3_4,
       ROUND(step4_delivered * 100.0 / step1_purchased, 2) AS overall_conv
FROM funnel;

-- Q5-1/5-2 Order fulfilment funnel (2017-01 to 2018-08, all order statuses)
-- Findings:
--   Purchase → approved 99.86%; approved → shipped 98.39%; shipped → delivered 98.80%
--   Overall delivery rate 97.07%
--   The largest drop-off is approved → shipped (1,595 orders), mainly out-of-stock or canceled — a seller-side issue
-- Recommendation:
--   Improve sellers' inventory syncing to avoid discovering stock-outs after payment


-- Q5-3 Average time spent at each step
SELECT ROUND(AVG(TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_approved_at)), 1) AS hrs_purchase_to_approve,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, order_approved_at, order_delivered_carrier_date)) / 24, 1)  AS days_approve_to_ship,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, order_delivered_carrier_date, order_delivered_customer_date)) / 24, 1)  AS days_ship_to_deliver,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, order_purchase_timestamp,order_delivered_customer_date)) / 24, 1)  AS days_total
FROM orders_clean
WHERE order_status = 'delivered'
  AND order_purchase_timestamp >= '2017-01-01'
  AND order_purchase_timestamp <  '2018-09-01'
  AND order_approved_at            >= order_purchase_timestamp
  AND order_delivered_carrier_date >= order_approved_at
  AND order_delivered_customer_date >= order_delivered_carrier_date;

-- Q5-3 Findings:
--   Purchase → approved 9.3 hours; approved → shipped 2.8 days; shipped → delivered 9.4 days; total 12.6 days
--   Carrier transit takes about 75% of the total time and is the main bottleneck
-- Combined with Q3: delays are the main driver of negative reviews, and most time is spent in transit
--   → improving logistics is the key lever for raising review scores
