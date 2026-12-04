-- Q1-1 Monthly revenue and number of orders
SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
       SUM(oi.price + oi.freight_value) AS revenue,
       COUNT(DISTINCT oi.order_id) AS n_orders
FROM orders_clean AS o
JOIN order_items_clean AS oi ON o.order_id=oi.order_id
WHERE o.order_status = 'delivered'
AND o.order_purchase_timestamp >= '2017-01-01'
AND o.order_purchase_timestamp <  '2018-09-01'
GROUP BY order_month
ORDER BY order_month;

WITH monthly AS (
   SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
       SUM(oi.price + oi.freight_value) AS revenue,
       COUNT(DISTINCT oi.order_id) AS n_orders
  FROM orders_clean AS o
  JOIN order_items_clean AS oi ON o.order_id=oi.order_id
  WHERE o.order_status = 'delivered'
  AND o.order_purchase_timestamp >= '2017-01-01'
  AND o.order_purchase_timestamp <  '2018-09-01'
  GROUP BY order_month
  ORDER BY order_month
)
SELECT order_month,
       revenue,
       n_orders,
       ROUND(revenue / n_orders, 2) AS aov,                 -- Average order value = revenue ÷ orders
       LAG(revenue) OVER (ORDER BY order_month) AS prev_revenue,        -- Previous month's revenue, using LAG
      ROUND(
           (revenue - LAG(revenue) OVER (ORDER BY order_month))
           / NULLIF(LAG(revenue) OVER (ORDER BY order_month), 0)
           * 100
       , 2) AS mom_growth_pct     -- (this month - last month) ÷ last month × 100
FROM monthly
ORDER BY order_month;


-- Q1 Findings:
-- 1. AOV stays between 146 and 170; revenue growth is driven by order volume
-- 2. Rapid growth in 2017; in 2018 MoM growth mostly stays within ±10% — a plateau
-- 3. Revenue +53.55% in 2017-11 (Black Friday), then -26.90% in December
-- Recommendations:
--   With growth slowing, raise AOV (bundles, free-shipping thresholds) to drive revenue
--   Plan inventory and logistics for the November peak in advance


-- Q1-3 Revenue and share by category
-- Q1-3 Revenue and share by category (top 10)
SELECT COALESCE(ct.product_category_name_english,
                NULLIF(p.product_category_name, ''),
                'unknown') AS category,
       SUM(oi.price + oi.freight_value) AS revenue,
       COUNT(DISTINCT oi.order_id) AS n_orders,
       ROUND(
           SUM(oi.price + oi.freight_value)
           / SUM(SUM(oi.price + oi.freight_value)) OVER ()
           * 100
       , 2) AS revenue_pct
FROM orders_clean AS o
JOIN order_items_clean AS oi ON o.order_id = oi.order_id
JOIN products AS p ON p.product_id = oi.product_id
LEFT JOIN category_translation AS ct ON p.product_category_name = ct.product_category_name
WHERE o.order_status = 'delivered'
  AND o.order_purchase_timestamp >= '2017-01-01'
  AND o.order_purchase_timestamp <  '2018-09-01'
GROUP BY category
ORDER BY revenue DESC
LIMIT 10;

-- Q1-3 Findings:
-- 1. The top 10 categories make up about 62% of revenue; the largest, health_beauty, is only 9.15% — revenue is diversified
-- 2. watches_gifts and bed_bath_table have similar revenue, but AOV is about 230 vs 132:
--    "high price, low volume" vs "low price, high volume"
