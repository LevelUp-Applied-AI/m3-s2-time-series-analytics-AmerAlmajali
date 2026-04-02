-- ============================================
-- GROWTH ANALYSIS
-- ============================================

-- Step 1: Monthly revenue and order volume
WITH monthly_metrics AS (
    SELECT
        DATE_TRUNC('month', o.order_date) AS month,
        ROUND(SUM(oi.quantity * oi.unit_price)::numeric, 2) AS revenue,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(DISTINCT o.customer_id) AS unique_customers,
        ROUND(SUM(oi.quantity * oi.unit_price)::numeric / 
              COUNT(DISTINCT o.order_id), 2) AS avg_order_value
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.status != 'cancelled'
    GROUP BY DATE_TRUNC('month', o.order_date)
),

-- Step 2: Add LAG to compare to previous month
monthly_growth AS (
    SELECT
        month,
        revenue,
        order_count,
        unique_customers,
        avg_order_value,
        LAG(revenue) OVER (ORDER BY month) AS prev_month_revenue,
        LAG(order_count) OVER (ORDER BY month) AS prev_month_orders,
        LAG(unique_customers) OVER (ORDER BY month) AS prev_month_customers,
        LAG(avg_order_value) OVER (ORDER BY month) AS prev_month_aov
    FROM monthly_metrics
),

-- Step 3: Quarterly revenue
quarterly_metrics AS (
    SELECT
        DATE_TRUNC('quarter', o.order_date) AS quarter,
        ROUND(SUM(oi.quantity * oi.unit_price)::numeric, 2) AS revenue,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.status != 'cancelled'
    GROUP BY DATE_TRUNC('quarter', o.order_date)
)

-- Final: Monthly growth rates
SELECT
    month,
    revenue,
    order_count,
    unique_customers,
    avg_order_value,
    ROUND(100.0 * (revenue - prev_month_revenue) / 
          NULLIF(prev_month_revenue, 0), 1) AS revenue_growth_pct,
    ROUND(100.0 * (order_count - prev_month_orders) / 
          NULLIF(prev_month_orders, 0), 1) AS order_growth_pct,
    ROUND(100.0 * (unique_customers - prev_month_customers) / 
          NULLIF(prev_month_customers, 0), 1) AS customer_growth_pct,
    ROUND(100.0 * (avg_order_value - prev_month_aov) / 
          NULLIF(prev_month_aov, 0), 1) AS aov_growth_pct
FROM monthly_growth
ORDER BY month;