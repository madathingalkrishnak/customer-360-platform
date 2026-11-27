-- =====================================================
-- Customer Lifetime Value (CLV) Analysis
-- Purpose: Calculate and analyze customer lifetime value
--          using transaction frequency and monetary patterns.
-- Method:  CLV = Avg Order Value × Purchase Frequency Score × Retention Multiplier
--          Retention multiplier is derived from engagement signals.
-- Note:    Since data was generated in a short window, we use
--          frequency-based projections rather than time-based rates.
-- =====================================================

USE ROLE C360_ANALYST;
USE WAREHOUSE C360_WH;

-- -------------------------------------------------
-- 2A: Individual CLV Calculation
-- Uses AOV × purchase count, with a retention
-- multiplier based on multi-channel engagement.
-- Customers active on more channels tend to retain longer.
-- -------------------------------------------------
WITH clv_calc AS (
    SELECT
        customer_id,
        customer_segment,
        lifetime_revenue,
        total_purchases,
        avg_order_value,
        data_source_count,
        has_clickstream_data,
        has_app_data,
        has_support_data,
        has_transaction_data,
        engagement_score,
        r_score,
        f_score,
        m_score,
        -- Retention multiplier: customers engaged across more channels
        -- are more likely to remain active. Scale 1.0 - 2.0
        1.0 + (data_source_count - 1) * 0.33 AS retention_multiplier,
        -- Projected CLV = lifetime revenue × retention multiplier
        -- This estimates future value based on current behavior
        ROUND(lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33), 2) AS projected_clv,
        -- Revenue efficiency: revenue per transaction
        CASE
            WHEN total_purchases > 0
            THEN ROUND(lifetime_revenue / total_purchases, 2)
            ELSE 0
        END AS revenue_per_purchase
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE lifetime_revenue > 0
)
SELECT
    customer_id,
    customer_segment,
    lifetime_revenue,
    total_purchases,
    avg_order_value,
    revenue_per_purchase,
    data_source_count,
    ROUND(retention_multiplier, 2) AS retention_multiplier,
    projected_clv,
    CASE
        WHEN projected_clv >= 1500 THEN 'Platinum'
        WHEN projected_clv >= 800 THEN 'Gold'
        WHEN projected_clv >= 400 THEN 'Silver'
        ELSE 'Bronze'
    END AS clv_tier
FROM clv_calc
ORDER BY projected_clv DESC
LIMIT 50;

-- -------------------------------------------------
-- 2B: CLV by Segment
-- Shows how projected value varies across segments.
-- Answers: "Which segments are worth investing in?"
-- -------------------------------------------------
WITH segment_clv AS (
    SELECT
        customer_segment,
        customer_id,
        lifetime_revenue,
        total_purchases,
        data_source_count,
        ROUND(lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33), 2) AS projected_clv
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE lifetime_revenue > 0
)
SELECT
    customer_segment,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_lifetime_revenue,
    ROUND(AVG(projected_clv), 2) AS avg_projected_clv,
    ROUND(SUM(projected_clv), 2) AS total_projected_clv,
    ROUND(100.0 * SUM(projected_clv) / SUM(SUM(projected_clv)) OVER (), 1) AS pct_of_total_clv,
    ROUND(AVG(total_purchases), 1) AS avg_purchases,
    ROUND(AVG(data_source_count), 1) AS avg_data_sources
FROM segment_clv
GROUP BY customer_segment
ORDER BY avg_projected_clv DESC;

-- -------------------------------------------------
-- 2C: CLV Tier Distribution
-- Shows how customers fall into value tiers.
-- Useful for resource allocation decisions.
-- -------------------------------------------------
WITH clv_tiers AS (
    SELECT
        customer_id,
        customer_segment,
        ROUND(lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33), 2) AS projected_clv,
        CASE
            WHEN lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33) >= 1500 THEN 'Platinum'
            WHEN lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33) >= 800 THEN 'Gold'
            WHEN lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33) >= 400 THEN 'Silver'
            ELSE 'Bronze'
        END AS clv_tier
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE lifetime_revenue > 0
)
SELECT
    clv_tier,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers,
    ROUND(AVG(projected_clv), 2) AS avg_projected_clv,
    ROUND(SUM(projected_clv), 2) AS total_projected_clv,
    ROUND(100.0 * SUM(projected_clv) / SUM(SUM(projected_clv)) OVER (), 1) AS pct_of_total_value
FROM clv_tiers
GROUP BY clv_tier
ORDER BY avg_projected_clv DESC;

-- -------------------------------------------------
-- 2D: High-Value Customers at Risk
-- The most critical business insight: customers with
-- high CLV but low recency scores. These need
-- immediate intervention.
-- -------------------------------------------------
SELECT
    customer_id,
    customer_segment,
    ROUND(lifetime_revenue * (1.0 + (data_source_count - 1) * 0.33), 2) AS projected_clv,
    lifetime_revenue,
    total_purchases,
    r_score,
    f_score,
    m_score,
    total_support_tickets,
    avg_sentiment_score
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
WHERE lifetime_revenue > 0
  AND m_score >= 4           -- High monetary value
  AND r_score <= 2           -- But haven't been active recently
ORDER BY lifetime_revenue DESC
LIMIT 20;