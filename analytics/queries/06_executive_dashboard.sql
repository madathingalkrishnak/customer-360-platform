-- =====================================================
-- Executive Dashboard KPIs
-- Purpose: Single query that powers a high-level dashboard
--          with all key metrics an executive needs.
-- Usage:   Connect to Tableau/PowerBI and schedule refresh.
-- =====================================================

USE ROLE C360_ANALYST;
USE WAREHOUSE C360_WH;

-- -------------------------------------------------
-- 6A: Executive KPI Summary
-- One row of top-line metrics for the dashboard header.
-- -------------------------------------------------
SELECT
    -- Customer Metrics
    COUNT(*) AS total_customers,
    SUM(CASE WHEN has_transaction_data THEN 1 ELSE 0 END) AS paying_customers,
    ROUND(100.0 * SUM(CASE WHEN has_transaction_data THEN 1 ELSE 0 END) / COUNT(*), 1) AS paying_pct,
    ROUND(AVG(data_source_count), 1) AS avg_data_sources_per_customer,

    -- Revenue Metrics
    ROUND(SUM(lifetime_revenue), 2) AS total_revenue,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue_per_customer,
    ROUND(AVG(CASE WHEN lifetime_revenue > 0 THEN avg_order_value END), 2) AS avg_order_value,
    SUM(total_purchases) AS total_purchases,
    SUM(total_refunds) AS total_refunds,
    ROUND(100.0 * SUM(total_refunds) / NULLIF(SUM(total_purchases), 0), 1) AS refund_rate_pct,

    -- Engagement Metrics
    SUM(total_web_interactions) AS total_web_events,
    SUM(total_app_interactions) AS total_app_events,
    ROUND(AVG(engagement_score), 1) AS avg_engagement_score,

    -- Support Metrics
    SUM(total_support_tickets) AS total_tickets,
    ROUND(AVG(CASE WHEN avg_sentiment_score IS NOT NULL THEN avg_sentiment_score END), 3) AS avg_sentiment,
    ROUND(AVG(CASE WHEN avg_resolution_minutes IS NOT NULL THEN avg_resolution_minutes END), 0) AS avg_resolution_min,

    -- Segment Health
    SUM(CASE WHEN customer_segment = 'Champions' THEN 1 ELSE 0 END) AS champions_count,
    SUM(CASE WHEN customer_segment = 'At Risk' THEN 1 ELSE 0 END) AS at_risk_count,
    SUM(CASE WHEN customer_segment = 'Lost' THEN 1 ELSE 0 END) AS lost_count

FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED;

-- -------------------------------------------------
-- 6B: Segment Heatmap Data
-- Powers a segment comparison heatmap on the dashboard.
-- Each row is a segment, columns are normalized metrics.
-- -------------------------------------------------
WITH segment_stats AS (
    SELECT
        customer_segment,
        COUNT(*) AS customer_count,
        ROUND(SUM(lifetime_revenue), 2) AS total_revenue,
        ROUND(AVG(lifetime_revenue), 2) AS avg_revenue,
        ROUND(AVG(total_purchases), 1) AS avg_purchases,
        ROUND(AVG(engagement_score), 1) AS avg_engagement,
        ROUND(AVG(CASE WHEN avg_sentiment_score IS NOT NULL THEN avg_sentiment_score END), 3) AS avg_sentiment,
        ROUND(AVG(total_support_tickets), 1) AS avg_tickets,
        ROUND(AVG(data_source_count), 1) AS avg_channels,
        SUM(CASE WHEN product_views > 0 THEN 1 ELSE 0 END) AS product_viewers,
        SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END) AS cart_adders,
        SUM(CASE WHEN web_checkouts > 0 THEN 1 ELSE 0 END) AS checkout_completers
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    GROUP BY customer_segment
)
SELECT
    customer_segment,
    customer_count,
    total_revenue,
    avg_revenue,
    avg_purchases,
    avg_engagement,
    avg_sentiment,
    avg_tickets,
    avg_channels,
    -- Web conversion rates per segment
    ROUND(100.0 * cart_adders / NULLIF(product_viewers, 0), 1) AS product_to_cart_pct,
    ROUND(100.0 * checkout_completers / NULLIF(cart_adders, 0), 1) AS cart_to_checkout_pct
FROM segment_stats
ORDER BY total_revenue DESC;

-- -------------------------------------------------
-- 6C: Multi-Channel Engagement Matrix
-- Shows how customers distribute across channel
-- combinations. Powers a Venn/UpSet diagram.
-- -------------------------------------------------
SELECT
    has_clickstream_data AS web,
    has_app_data AS app,
    has_support_data AS support,
    has_transaction_data AS transactions,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue,
    ROUND(AVG(engagement_score), 1) AS avg_engagement
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
GROUP BY has_clickstream_data, has_app_data, has_support_data, has_transaction_data
ORDER BY customer_count DESC;