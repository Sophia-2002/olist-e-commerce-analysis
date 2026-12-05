# Olist E-Commerce Analysis with SQL

An end-to-end SQL analysis of ~100K orders from Olist, a Brazilian e-commerce marketplace. The project covers data profiling, cleaning, and five business questions on revenue growth, customer retention, delivery performance, seller performance, and order fulfilment.

**Tools:** MySQL · VS Code
**Skills:** multi-table JOINs · CTEs · window functions (LAG, ROW_NUMBER, NTILE, SUM OVER) · cohort analysis · funnel analysis · CASE WHEN · data cleaning and validation

---

## Key Insights

| # | Question | Key finding |
|---|---|---|
| Q1 | Where does revenue growth come from? | Growth is driven by **order volume**, not basket size — AOV stayed flat at 146–170 BRL while orders grew ~8x. Growth plateaued in 2018. |
| Q2 | Do customers come back? | Only **2.16%** of customers repurchase within 30 days (2.50% within 90 days). Monthly cohort retention stays **below 1%**. |
| Q3 | Do delivery delays hurt reviews? | Yes, sharply. Orders delayed 7+ days average **1.70 / 5**, with **79%** negative reviews, vs 4.29 for early deliveries. |
| Q4 | How concentrated is seller revenue? | The top 20% of sellers generate **81.5%** of revenue. Several high-revenue sellers have consistently low scores. |
| Q5 | Where do orders get stuck? | 97% of orders are delivered. Carrier transit takes **~75%** of the 12.6-day average fulfilment time. |

---

## Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle)

- 9 tables, ~100K orders, September 2016 – October 2018
- Orders, order items, payments, reviews, customers, products, sellers, geolocation, and category translations

The raw CSV files are not included in this repository. Download them from Kaggle and place them in `data/`.

---

## Repository Structure

```
olist-sql-analysis/
├── README.md
├── sql/
│   ├── 01_data_profiling.sql          -- row counts, primary keys, status distribution, missing values
│   ├── 02_data_cleaning.sql           -- type conversion into *_clean tables, indexes
│   ├── 03_data_quality_checks.sql     -- monthly coverage, referential integrity, sanity checks
│   ├── 04_q1_revenue_growth.sql
│   ├── 05_q2_retention.sql
│   ├── 06_q3_delivery_vs_review.sql
│   ├── 07_q4_seller_performance.sql
│   └── 08_q5_fulfilment_funnel.sql
├── powerbi_data/                              -- query outputs exported from MySQL (.tsv), used by Power BI
│   ├── monthly_revenue.tsv
│   ├── category_revenue.tsv
│   ├── cohort_retention.tsv
│   ├── delay_vs_score.tsv
│   ├── seller_quintiles.tsv
│   ├── risk_sellers.tsv
│   └── funnel.tsv
├── powerbi/
│   └──olist_powerbi.pbix             -- 5-page interactive dashboard
└── images/
    ├── 01_overview.png
    ├── 02_revenue.png
    ├── 03_retention.png
    ├── 04_delivery.png
    └── 05_sellers.png
```
---

## Data Preparation

### Table grain and primary keys

Primary keys were not defined in the raw data, so each one was inferred and then verified by comparing `COUNT(*)` with `COUNT(DISTINCT key)`.

| Table | One row represents | Primary key |
|---|---|---|
| orders | One order | `order_id` |
| order_items | One item within an order | `(order_id, order_item_id)` |
| payments | One payment within an order | `(order_id, payment_sequential)` |
| reviews | One review linked to one order | `(review_id, order_id)` |
| customers | The customer record for one order | `customer_id` |
| products | One product | `product_id` |
| sellers | One seller | `seller_id` |
| category_translation | One category translation | `product_category_name` |
| geolocation | One coordinate pair within a zip code | none |

### Data quality issues and decisions

| Issue | Decision |
|---|---|
| A new `customer_id` is created for every order, so one person can have many IDs | Use `customer_unique_id` for all customer-level analysis (otherwise repeat rate would be ~0%) |
| One order can have multiple reviews | Keep only the latest review per order (`ROW_NUMBER`) |
| All columns imported as text | Converted dates to `DATETIME`, amounts to `DECIMAL(10,2)`, IDs and scores to integers; empty strings converted to `NULL` |
| 2016 data is sparse (2016-11 missing) and data after 2018-08 is near zero | Time-series analysis limited to **2017-01 to 2018-08** |
| 166 orders shipped before purchase; 23 delivered before shipping | Excluded from delivery (Q3) and funnel timing (Q5) analysis |
| 8 delivered orders have no delivery date | Excluded from delivery analysis |
| 610 products have no category; 2 categories have no English translation | No category → `'unknown'`; missing translations added manually |

### Metric definitions

- **Revenue** = `price + freight_value` from delivered orders (what the customer paid for products and shipping)
- **Orders** = `COUNT(DISTINCT order_id)`, since one order can span several item rows
- **Period** = orders purchased between 2017-01-01 and 2018-08-31, unless stated otherwise

---

## Analysis

### Q1. Revenue growth and seasonality

Monthly revenue, order count, AOV, and month-over-month growth, using `LAG()` inside a CTE.

- Revenue grew from 127K BRL (Jan 2017) to around 1M BRL per month in 2018.
- **AOV stayed between 146 and 170 BRL** throughout, so growth came almost entirely from more orders.
- 2017 saw rapid growth; in 2018 MoM growth mostly stayed within ±10%, suggesting a **plateau**.
- **November 2017 revenue jumped 53.6%** (Black Friday), followed by a 26.9% drop in December.

**By category:** the top 10 categories account for about 62% of revenue, and the largest (health_beauty) is only 9.2%, so revenue is well diversified. Categories with similar revenue can follow very different models: watches_gifts (AOV ~230) is "high price, low volume", while bed_bath_table (AOV ~132) is "low price, high volume".

### Q2. Customer retention

Repeat purchase rates and a monthly cohort retention table, using CTEs, `DATEDIFF`, window functions, and a `CASE WHEN` pivot.

| Window | Customers | Repeat customers | Repeat rate |
|---|---|---|---|
| 30 days | 93,358 | 2,015 | 2.16% |
| 90 days* | 75,387 | 1,886 | 2.50% |

\* Only customers whose first purchase was before 2018-06-01, so every customer has a full 90-day observation window (avoids right-censoring).

**Cohort retention (selected cohorts, % of cohort purchasing again in month N):**

| Cohort | Size | M1 | M2 | M3 | M4 | M5 | M6 |
|---|---|---|---|---|---|---|---|
| 2017-01 | 717 | 0.28 | 0.28 | 0.14 | 0.42 | 0.14 | 0.42 |
| 2017-05 | 3,451 | 0.46 | 0.46 | 0.29 | 0.29 | 0.32 | 0.41 |
| 2017-11 | 7,060 | 0.57 | 0.37 | 0.17 | 0.17 | 0.18 | 0.11 |
| 2018-02 | 6,288 | 0.35 | 0.40 | 0.30 | 0.25 | 0.22 | 0.21 |

- Retention is **below 1% in every month for every cohort**, and it does not improve over time.
- Extending the window from 30 to 90 days adds very little, so most repeat purchases happen soon after the first order.
- The Black Friday cohort (2017-11) was the largest but had one of the lowest 6-month retention rates, which suggests promotion-driven customers are less loyal.

### Q3. Delivery delays vs review scores

Each delivered order was grouped by delay (actual vs estimated delivery date) and joined to its latest review.

| Delay group | Orders | Avg score | Negative reviews (1–2★) |
|---|---|---|---|
| Early | 87,979 | 4.29 | 9.2% |
| On time | 1,279 | 4.03 | 12.4% |
| Late 1–7 days | 3,597 | 2.71 | 49.4% |
| Late 7+ days | 2,781 | 1.70 | 79.3% |

- Even a short delay cuts the average score sharply: **half of customers whose order is 1–7 days late leave a negative review**.
- Late orders are only ~6.6% of orders but produce a disproportionate share of negative reviews.
- Olist's estimated delivery dates are conservative: 92% of orders arrive early.

### Q4. Seller performance

**Pareto analysis** with `NTILE(5)`:

| Seller group | Share of revenue |
|---|---|
| Top 20% (589 sellers) | **81.5%** |
| Next 20% | 12.3% |
| Bottom 60% | 6.2% |

**At-risk sellers:** sellers in the top 20% by revenue whose average review score is below **3.63** (the mean score of top sellers minus one standard deviation), with at least 30 reviewed orders to avoid unreliable small samples.

- The largest at-risk seller generated about 238K BRL from 973 orders but averaged only **3.34**.
- The query lists the 10 largest at-risk sellers by revenue; these are a priority for seller support.

### Q5. Order fulfilment funnel

| Step | Orders | Step conversion | Overall |
|---|---|---|---|
| Purchased | 99,092 | – | 100% |
| Payment approved | 98,957 | 99.86% | 99.86% |
| Handed to carrier | 97,362 | 98.39% | 98.25% |
| Delivered | 96,189 | 98.80% | 97.07% |

**Average time per step (delivered orders):**

| Step | Avg time | Share of total |
|---|---|---|
| Purchase → approved | 9.3 hours | ~3% |
| Approved → handed to carrier | 2.8 days | ~22% |
| Carrier → delivered | 9.4 days | ~75% |
| **Total** | **12.6 days** | |

- The biggest drop-off is between approval and shipping (1,595 orders), mostly unavailable or canceled orders — a seller-side stock issue.
- **Carrier transit is the main bottleneck**, taking three quarters of total fulfilment time.

---

## Recommendations

1. **Improve logistics first.** Delays are the strongest driver of negative reviews (Q3), and most fulfilment time is spent in transit (Q5). Better carrier performance or regional warehousing would have the biggest impact on customer satisfaction.
2. **Invest in post-purchase retention.** With repeat rates around 2%, growth depends on acquiring new customers. Re-marketing (coupons, recommendation emails) should target the first 30 days after a purchase.
3. **Raise basket size.** AOV has been flat, so bundles and free-shipping thresholds could restart revenue growth as order volume plateaus.
4. **Support key sellers.** Revenue is highly concentrated, so high-revenue sellers with low scores should get proactive support, and seller scores should be monitored over time.
5. **Evaluate promotions on retention, not just acquisition.** Black Friday brought many new customers who rarely returned.

---

## Limitations

- Revenue includes freight, which is largely paid to carriers rather than kept by the platform or sellers.
- Seller scores assign an order's review to every seller in that order, and an order with several items from the same seller is weighted more heavily.
- Cohorts from 2018-03 onwards do not have a full six-month observation window.
- The dataset is anonymised, so seller and customer identities and some business context are unavailable.

---

## How to Reproduce

1. Download the dataset from Kaggle and place the CSV files in `powerbi_data/`.
2. Create a MySQL database and import each CSV as a table, using these names: `orders`, `order_items`, `payments`, `reviews`, `customers`, `products`, `sellers`, `geolocation`, `category_translation`.
3. Run the scripts in `sql/` in order (`01` → `08`). `02_data_cleaning.sql` creates the `*_clean` tables that the later scripts use.

---
## Power BI Dashboard

A 5-page interactive dashboard built on the SQL outputs above.

![Overview](powerbi/screenshots/01_overview.png)

| Page | Business question |
|---|---|
| Overview | How big is the business, and what drives growth? |
| Revenue | When did revenue grow, and which categories lead? |
| Retention | Do customers come back? |
| Delivery | How do late deliveries affect ratings? |
| Sellers | Is revenue concentrated, and which top sellers are at risk? |

<details>
<summary>View all pages</summary>

![Revenue](powerbi/screenshots/02_revenue.png)
![Retention](powerbi/screenshots/03_retention.png)
![Delivery](powerbi/screenshots/04_delivery.png)
![Sellers](powerbi/screenshots/05_sellers.png)

</details>

### Technical notes
- **DAX measures** for all KPIs (e.g. AOV = total revenue ÷ total orders, not an average of monthly AOVs)
- **Cumulative share** for the Pareto chart using `CALCULATE` + `FILTER` + `ALL`
- **Matrix totals disabled** on the cohort heatmap, since retention rates are not additive
- Auto date/time disabled, because data was pre-aggregated to monthly level in SQL
- Custom theme (`olist_theme.json`) for consistent styling
- 30/90-day repurchase rates are hard-coded from `XX_retention.sql` (not in exported tables)
---
**Author:** Sophia Su · [LinkedIn](https://www.linkedin.com/in/yi-wen-su-523a54433)

