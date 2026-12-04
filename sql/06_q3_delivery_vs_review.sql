-- Q3 Do delivery delays lower review scores?
-- Q3-1 Delay in days for each order
SELECT order_id,
      DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) AS delay_days
FROM orders_clean
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_delivered_carrier_date >= order_purchase_timestamp -- exclude orders shipped before purchase
  AND order_delivered_customer_date >= order_delivered_carrier_date;  -- exclude orders delivered before shipping

-- Range of delay days
SELECT MIN(delay_days), MAX(delay_days), AVG(delay_days)
FROM (SELECT order_id,
      DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) AS delay_days
FROM orders_clean
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_delivered_carrier_date >= order_purchase_timestamp -- exclude orders shipped before purchase
  AND order_delivered_customer_date >= order_delivered_carrier_date  -- exclude orders delivered before shipping

) AS t;

-- --
WITH delays AS (
  SELECT order_id,
      DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) AS delay_days
  FROM orders_clean
  WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_delivered_carrier_date >= order_purchase_timestamp -- exclude orders shipped before purchase
  AND order_delivered_customer_date >= order_delivered_carrier_date -- exclude orders delivered before shipping
),
deliveries AS (
  SELECT order_id, delay_days,
   -- Group orders by delay
    CASE WHEN delay_days < 0 THEN 'early'
     WHEN delay_days = 0 THEN 'on_time'
     WHEN delay_days BETWEEN 1 AND 7 THEN 'late_1_7'
     ELSE 'late_7plus'
    END AS delay_group
FROM delays

),
latest_reviews AS (
    SELECT order_id,
           review_score,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY review_creation_date DESC) AS rn
    FROM reviews_clean
)

SELECT d.delay_group,
       COUNT(*) AS n_orders,
       ROUND(AVG(r.review_score), 2) AS avg_score,
       ROUND(AVG(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) * 100, 2) AS negative_pct
FROM deliveries AS d
JOIN latest_reviews AS r ON d.order_id = r.order_id
WHERE r.rn = 1
GROUP BY d.delay_group
ORDER BY FIELD(d.delay_group, 'early', 'on_time', 'late_1_7', 'late_7plus');


-- Q3 Delivery delay vs review score
-- Scope: delivered orders with valid timestamp order and a review; latest review per order
-- Findings:
-- 1. Early deliveries average 4.29; a 1–7 day delay drops the average to 2.71, with 49% negative reviews
-- 2. Delays of more than 7 days average only 1.70, with 79% negative reviews
-- 3. Late orders are only about 6.6% of orders but generate a large share of negative reviews
-- Recommendations:
--   Reducing delays is the most direct way to raise review scores; prioritise orders delayed by 7+ days
--   Proactively notify customers when an order is likely to be late to reduce negative reviews
