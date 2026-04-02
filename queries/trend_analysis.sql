-- ============================================
-- TREND ANALYSIS — Moving Averages
-- ============================================

-- Step 1: Daily revenue and order count
WITH daily_metrics AS (
    SELECT
        DATE_TRUNC('day', o.order_date) AS day,
        ROUND(SUM(oi.quantity * oi.unit_price)::numeric, 2) AS daily_revenue,
        COUNT(DISTINCT o.order_id) AS daily_orders
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.status != 'cancelled'
    GROUP BY DATE_TRUNC('day', o.order_date)
)

-- Final: Moving averages using ROWS BETWEEN
SELECT
    day,
    daily_revenue,
    daily_orders,

    -- 7-day moving average of revenue
    ROUND(AVG(daily_revenue) OVER (
        ORDER BY day
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    )::numeric, 2) AS revenue_7day_avg,

    -- 30-day moving average of revenue
    ROUND(AVG(daily_revenue) OVER (
        ORDER BY day
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    )::numeric, 2) AS revenue_30day_avg,

    -- 7-day moving average of order count
    ROUND(AVG(daily_orders) OVER (
        ORDER BY day
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    )::numeric, 2) AS orders_7day_avg

FROM daily_metrics
ORDER BY day;