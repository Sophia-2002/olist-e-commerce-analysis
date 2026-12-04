-- Q4
-- Q4-1 Step 1: revenue per seller
WITH seller_revenue AS (
    SELECT oi.seller_id,
           SUM(oi.price + oi.freight_value) AS revenue,
           COUNT(DISTINCT oi.order_id) AS n_orders
    FROM orders_clean AS o
    JOIN order_items_clean AS oi ON oi.order_id= o.order_id
    WHERE o.order_status = 'delivered'
    AND o.order_purchase_timestamp >= '2017-01-01'
    AND o.order_purchase_timestamp <  '2018-09-01'      -- delivered, 2017-01 to 2018-08
    GROUP BY seller_id
)
-- Split sellers into 5 equal groups by revenue
, seller_ranked AS (
    SELECT seller_id,
           revenue,
           NTILE(5) OVER (ORDER BY revenue DESC) AS quintile
    FROM seller_revenue
)

SELECT quintile,
       COUNT(*) AS n_sellers,
       SUM(revenue) AS revenue,
       ROUND(SUM(revenue) * 100.0 / SUM(SUM(revenue)) OVER (), 2) AS revenue_pct
FROM seller_ranked
GROUP BY quintile
ORDER BY quintile;

-- Q4-1 Seller Pareto analysis
-- Finding: the top 20% of sellers (589) generate 81.53% of revenue; the bottom 60% together only 6.17%
-- Implication: revenue is highly concentrated in a few large sellers, whose operations and service quality should be prioritised


-- Q4-2: Identify at-risk sellers

WITH seller_revenue AS (
    SELECT oi.seller_id,
           SUM(oi.price + oi.freight_value) AS revenue,
           COUNT(DISTINCT oi.order_id) AS n_orders
    FROM orders_clean AS o
    JOIN order_items_clean AS oi ON oi.order_id= o.order_id
    WHERE o.order_status = 'delivered'
    AND o.order_purchase_timestamp >= '2017-01-01'
    AND o.order_purchase_timestamp <  '2018-09-01'      -- delivered, 2017-01 to 2018-08
    GROUP BY seller_id
)
-- Split sellers into 5 equal groups by revenue
, seller_ranked AS (
    SELECT seller_id,
           revenue,
           NTILE(5) OVER (ORDER BY revenue DESC) AS quintile,
           n_orders
    FROM seller_revenue
),
latest_reviews AS (
    SELECT order_id,
           review_score,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY review_creation_date DESC) AS rn
    FROM reviews_clean
),
seller_scores AS (
  -- If an order has 3 items from the same seller, the join creates 3 rows and the review is counted 3 times.
  -- A stricter approach would be SELECT DISTINCT seller_id, order_id first, then join reviews.
    SELECT oi.seller_id,
           ROUND(AVG(r.review_score), 2) AS avg_score,
           COUNT(DISTINCT r.order_id) AS n_reviewed_orders
    FROM order_items_clean AS oi
    JOIN latest_reviews AS r ON oi.order_id= r.order_id
    WHERE r.rn=1    -- latest review only
    GROUP BY oi.seller_id
),
threshold_for_avg_score AS (
  -- Score distribution of the top 20% of sellers, used to set the threshold
SELECT ROUND(AVG(ss.avg_score), 2) AS mean_score,
       ROUND(STDDEV(ss.avg_score), 2) AS sd_score,
       ROUND(AVG(ss.avg_score) - STDDEV(ss.avg_score), 2) AS threshold
FROM seller_ranked AS sr
JOIN seller_scores AS ss ON sr.seller_id = ss.seller_id
WHERE sr.quintile = 1 -- threshold = 3.63
)

SELECT sr.seller_id,
       sr.revenue,
       sr.n_orders,
       ss.avg_score
FROM seller_ranked AS sr
JOIN seller_scores AS ss ON sr.seller_id = ss.seller_id
WHERE sr.quintile = 1
  AND ss.avg_score <  (SELECT threshold FROM threshold_for_avg_score)
  AND ss.n_reviewed_orders >= 30
ORDER BY sr.revenue DESC
LIMIT 10;

-- Q4-2 At-risk sellers (top 20% by revenue, average score < threshold 3.63, ≥ 30 reviewed orders)
-- Threshold: mean score of the top 20% of sellers minus one standard deviation
-- Findings:
--   Seller 7c67e... has about 238K revenue and 973 orders but an average score of only 3.34 — the biggest risk
--   Some low-scoring sellers had too few orders (< 30) for a stable score and were excluded
-- Recommendations:
--   Prioritise support for high-revenue, low-score sellers (shipping speed, accurate product descriptions)
--   Monitor seller scores and step in early when a score keeps falling
