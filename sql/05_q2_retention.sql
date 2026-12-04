-- Q2 Customer retention (cohorts, repeat purchase rate)

-- -- Q2-1 First purchase date for each customer

SELECT c.customer_unique_id,
       MIN(o.order_purchase_timestamp) AS first_purchase
FROM orders_clean AS o
JOIN customers AS c ON c.customer_id= o.customer_id
WHERE order_status='delivered'
GROUP BY c.customer_unique_id;

-- Q2-2 30-day repeat purchase rate
WITH first_orders AS (
  SELECT c.customer_unique_id,
       MIN(o.order_purchase_timestamp) AS first_purchase
  FROM orders_clean AS o
  JOIN customers AS c ON c.customer_id= o.customer_id
  WHERE order_status='delivered'
  GROUP BY c.customer_unique_id
),
all_orders AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp
    FROM orders_clean AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
)
SELECT COUNT(DISTINCT f.customer_unique_id) AS total_customers,
       COUNT(DISTINCT a.customer_unique_id ) AS repeat_30d,
       ROUND(COUNT(DISTINCT a.customer_unique_id) * 100.0
      / COUNT(DISTINCT f.customer_unique_id), 2) AS repeat_rate_30d
FROM first_orders AS f
LEFT JOIN all_orders AS a
       ON f.customer_unique_id = a.customer_unique_id
      AND DATEDIFF(a.order_purchase_timestamp, f.first_purchase) BETWEEN 1 AND 30; -- DATEDIFF(later, earlier)
/* The data ends in late 2018-08. If a customer first buys on 2018-08-20:

there are only about 10 days left to observe them;
even if they would repurchase on day 60, the data cannot show it;
yet they are still counted in the denominator, pulling the repeat rate down.
*/

-- 90-day repeat purchase rate
WITH first_orders AS (
  SELECT c.customer_unique_id,
       MIN(o.order_purchase_timestamp) AS first_purchase
  FROM orders_clean AS o
  JOIN customers AS c ON c.customer_id= o.customer_id
  WHERE order_status='delivered'
  GROUP BY c.customer_unique_id
  HAVING MIN(o.order_purchase_timestamp) < '2018-06-01'
),
all_orders AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp
    FROM orders_clean AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
)
SELECT COUNT(DISTINCT f.customer_unique_id) AS total_customers,
       COUNT(DISTINCT a.customer_unique_id ) AS repeat_90d,
       ROUND(COUNT(DISTINCT a.customer_unique_id) * 100.0
      / COUNT(DISTINCT f.customer_unique_id), 2) AS repeat_rate_90d
FROM first_orders AS f
LEFT JOIN all_orders AS a
       ON f.customer_unique_id = a.customer_unique_id
      AND DATEDIFF(a.order_purchase_timestamp, f.first_purchase) BETWEEN 1 AND 90; -- DATEDIFF(later, earlier)


-- Q2-2 Findings:
-- 30-day repeat rate 2.16%; 90-day repeat rate 2.50% (only customers whose first purchase
--   was before 2018-06-01, so each has a full 90-day observation window)
-- → Repeat purchasing is very low, and most repeats happen within 30 days of the first order
-- Recommendation: focus re-marketing on the first 30 days after the first purchase

-- Q2-3
WITH first_orders AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS first_purchase
    FROM orders_clean AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
all_orders AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp
    FROM orders_clean AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
),
customer_months AS (
    SELECT f.customer_unique_id,
           DATE_FORMAT(f.first_purchase, '%Y-%m') AS cohort_month,
           (DATE_FORMAT(a.order_purchase_timestamp, '%Y')- DATE_FORMAT(f.first_purchase, '%Y')) *12+(DATE_FORMAT(a.order_purchase_timestamp, '%m')- DATE_FORMAT(f.first_purchase, '%m')) AS month_number
            -- (order year − first purchase year) × 12 + (order month − first purchase month)
    FROM first_orders AS f
    JOIN all_orders AS a ON f.customer_unique_id = a.customer_unique_id
)

SELECT cohort_month,
       month_number,
       COUNT(DISTINCT customer_unique_id) AS n_customers
FROM customer_months
WHERE cohort_month BETWEEN '2017-01' AND '2018-08'
GROUP BY cohort_month, month_number
ORDER BY cohort_month, month_number;


-- Calculate retention rate
WITH first_orders AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS first_purchase
    FROM orders_clean AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
all_orders AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp
    FROM orders_clean AS o
    JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
),
customer_months AS (
    SELECT f.customer_unique_id,
           DATE_FORMAT(f.first_purchase, '%Y-%m') AS cohort_month,
           (DATE_FORMAT(a.order_purchase_timestamp, '%Y')- DATE_FORMAT(f.first_purchase, '%Y')) *12+(DATE_FORMAT(a.order_purchase_timestamp, '%m')- DATE_FORMAT(f.first_purchase, '%m')) AS month_number
            -- (order year − first purchase year) × 12 + (order month − first purchase month)
    FROM first_orders AS f
    JOIN all_orders AS a ON f.customer_unique_id = a.customer_unique_id
),
cohort_counts AS(SELECT cohort_month,
       month_number,
       COUNT(DISTINCT customer_unique_id) AS n_customers
FROM customer_months
WHERE cohort_month BETWEEN '2017-01' AND '2018-08'
GROUP BY cohort_month, month_number
ORDER BY cohort_month, month_number),
retention AS(
SELECT cohort_month,
       month_number,
       n_customers,
       MAX(CASE WHEN month_number = 0 THEN n_customers END) OVER (PARTITION BY cohort_month) AS cohort_size,
       ROUND(n_customers * 100.0
      / MAX(CASE WHEN month_number = 0 THEN n_customers END) OVER (PARTITION BY cohort_month)
      , 2) AS retention_pct
       -- ROUND(n_customers * 100.0 / (SELECT n_customers FROM cohort_counts AS c WHERE c.month_number=0 AND  c.cohort_month=cohort_counts.cohort_month), 2) AS retention_pct
FROM cohort_counts
ORDER BY cohort_month, month_number)

SELECT cohort_month,
       MAX(cohort_size) AS cohort_size,
       MAX(CASE WHEN month_number = 1 THEN retention_pct ELSE 0 END) AS m1,
       MAX(CASE WHEN month_number = 2 THEN retention_pct ELSE 0 END) AS m2,
       MAX(CASE WHEN month_number = 3 THEN retention_pct ELSE 0 END) AS m3,
       MAX(CASE WHEN month_number = 4 THEN retention_pct ELSE 0 END) AS m4,
       MAX(CASE WHEN month_number = 5 THEN retention_pct ELSE 0 END) AS m5,
       MAX(CASE WHEN month_number = 6 THEN retention_pct ELSE 0 END) AS m6
FROM retention
GROUP BY cohort_month
ORDER BY cohort_month;

-- Q2-3 Cohort retention table (first-purchase cohorts 2017-01 to 2018-08, months 1–6)
-- Findings:
-- 1. Month-1 retention is about 0.2%–0.7% for every cohort, and below 1% afterwards
-- 2. Retention does not improve over time — the platform lacks an effective return mechanism
-- 3. The 2017-11 (Black Friday) cohort is the largest, but month-6 retention is only 0.11% — promotion-driven customers are less loyal
-- 4. Cohorts from 2018-03 onwards lack a full observation window; the zeros in the bottom-right are not churn
-- Recommendations:
--   Revenue depends heavily on new customers; invest in post-purchase re-marketing (coupons, recommendation emails)
--   When evaluating promotions, track the follow-up retention of new customers, not just how many were acquired
