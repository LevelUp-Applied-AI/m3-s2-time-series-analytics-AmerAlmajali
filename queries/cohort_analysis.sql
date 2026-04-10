-- ============================================
-- COHORT ANALYSIS
-- ============================================

-- Step 1: Find each customer's first purchase date
-- using ROW_NUMBER to rank their orders by date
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

-- Step 2: Keep only the first purchase (rank = 1)
first_purchases AS (
    SELECT
        customer_id,
        order_date AS first_purchase_date,
        DATE_TRUNC('month', order_date) AS cohort_month
    FROM customer_first_purchase
    WHERE purchase_rank = 1
),

-- Step 3: Count cohort sizes
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(customer_id) AS cohort_size
    FROM first_purchases
    GROUP BY cohort_month
),

-- Step 4: Find repeat purchases within 30/60/90 days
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
)

-- Final: Cohort retention rates
SELECT
    cs.cohort_month,
    cs.cohort_size,
    COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '30 days'
               THEN 1 END) AS retained_30d,
    COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '60 days'
               THEN 1 END) AS retained_60d,
    COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '90 days'
               THEN 1 END) AS retained_90d,
    ROUND(100.0 * COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '30 days'
               THEN 1 END) / cs.cohort_size, 1) AS retention_rate_30d,
    ROUND(100.0 * COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '60 days'
               THEN 1 END) / cs.cohort_size, 1) AS retention_rate_60d,
    ROUND(100.0 * COUNT(CASE WHEN r.next_purchase_date <= r.first_purchase_date + INTERVAL '90 days'
               THEN 1 END) / cs.cohort_size, 1) AS retention_rate_90d
FROM cohort_sizes cs
JOIN retention r ON cs.cohort_month = r.cohort_month
GROUP BY cs.cohort_month, cs.cohort_size
ORDER BY cs.cohort_month;