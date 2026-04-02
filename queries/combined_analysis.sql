-- ============================================
-- COMBINED ANALYSIS
-- ============================================

-- Query 1: Cohort retention rates with period-over-period change
-- Combines ROW_NUMBER + LAG
WITH customer_first_purchase AS (
    SELECT
        customer_id,
        order_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_date ASC
        ) AS purchase_rank
    FROM orders
    WHERE status != 'cancelled'
),

first_purchases AS (
    SELECT
        customer_id,
        order_date AS first_purchase_date,
        DATE_TRUNC('month', order_date) AS cohort_month
    FROM customer_first_purchase
    WHERE purchase_rank = 1
),

cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(customer_id) AS cohort_size
    FROM first_purchases
    GROUP BY cohort_month
),

retention AS (
    SELECT
        fp.customer_id,
        fp.cohort_month,
        fp.first_purchase_date,
        MIN(o.order_date) AS next_purchase_date
    FROM first_purchases fp
    LEFT JOIN orders o
        ON fp.customer_id = o.customer_id
        AND o.order_date > fp.first_purchase_date
        AND o.status != 'cancelled'
    GROUP BY fp.customer_id, fp.cohort_month, fp.first_purchase_date
),

cohort_retention AS (
    SELECT
        cs.cohort_month,
        cs.cohort_size,
        ROUND(100.0 * COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '30 days'
                   THEN 1 END) / cs.cohort_size, 1) AS retention_rate_30d
    FROM cohort_sizes cs
    JOIN retention r ON cs.cohort_month = r.cohort_month
    GROUP BY cs.cohort_month, cs.cohort_size
),

query1_result AS (
    SELECT
        cohort_month,
        cohort_size,
        retention_rate_30d,
        LAG(retention_rate_30d) OVER (ORDER BY cohort_month) AS prev_month_retention,
        ROUND(retention_rate_30d - LAG(retention_rate_30d) OVER (
            ORDER BY cohort_month), 1) AS retention_change
    FROM cohort_retention
)

SELECT * FROM query1_result
ORDER BY cohort_month;

-- ============================================
-- Query 2: Category revenue share with moving average trend
-- Combines SUM window + frame specification
-- ============================================

WITH daily_category_revenue AS (
    SELECT
        DATE_TRUNC('month', o.order_date) AS month,
        p.category,
        ROUND(SUM(oi.quantity * oi.unit_price)::numeric, 2) AS category_revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    WHERE o.status != 'cancelled'
    GROUP BY DATE_TRUNC('month', o.order_date), p.category
),

category_with_total AS (
    SELECT
        month,
        category,
        category_revenue,
        SUM(category_revenue) OVER (PARTITION BY month) AS total_month_revenue
    FROM daily_category_revenue
),

category_share AS (
    SELECT
        month,
        category,
        category_revenue,
        ROUND(100.0 * category_revenue / total_month_revenue, 1) AS revenue_share_pct,
        ROUND(AVG(category_revenue) OVER (
            PARTITION BY category
            ORDER BY month
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        )::numeric, 2) AS revenue_3mo_avg
    FROM category_with_total
)

SELECT
    month,
    category,
    category_revenue,
    revenue_share_pct,
    revenue_3mo_avg,
    LAG(revenue_share_pct) OVER (
        PARTITION BY category
        ORDER BY month
    ) AS prev_share_pct,
    ROUND(revenue_share_pct - LAG(revenue_share_pct) OVER (
        PARTITION BY category
        ORDER BY month
    ), 1) AS share_change
FROM category_share
ORDER BY month, revenue_share_pct DESC;