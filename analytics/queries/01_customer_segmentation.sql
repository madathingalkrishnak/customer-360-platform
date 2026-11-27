-- =====================================================
-- Customer Segmentation Analysis
-- Purpose: Analyze customer segments from the Customer 360
--          unified view to understand segment distribution,
--          revenue concentration, and behavioral patterns.
-- Source: STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
-- =====================================================

USE ROLE C360_ANALYST;
USE WAREHOUSE C360_WH;


-- -------------------------------------------------
-- 1A: Segment Distribution & Revenue Contribution
-- Shows how many customers are in each segment and
-- what percentage of total revenue each segment drives.
-- This is the classic "80/20 rule" check.
-- -------------------------------------------------
WITH segment_metrics AS (
    SELECT
        customer_segment,
        COUNT(*) AS customer_count,
        ROUND(SUM(lifetime_revenue), 2) AS total_revenue,
        ROUND(AVG(lifetime_revenue), 2) AS avg_revenue_per_customer,
        ROUND(AVG(total_transactions), 1) AS avg_transactions,
        ROUND(AVG(avg_order_value), 2) AS avg_aov,
        ROUND(AVG(engagement_score), 2) AS avg_engagement
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    GROUP BY customer_segment
)
SELECT
    customer_segment,
    customer_count,
    ROUND(100.0 * customer_count / SUM(customer_count) OVER (), 1) AS pct_of_customers,
    total_revenue,
    ROUND(100.0 * total_revenue / SUM(total_revenue) OVER (), 1) AS pct_of_revenue,
    avg_revenue_per_customer,
    avg_transactions,
    avg_aov,
    avg_engagement
FROM segment_metrics
ORDER BY total_revenue DESC;

-- -------------------------------------------------
-- 1B: RFM Score Distribution
-- Shows how recency, frequency, and monetary scores
-- are distributed. Useful for validating that NTILE
-- created roughly equal buckets.
-- -------------------------------------------------
SELECT
    'Recency' AS rfm_dimension,
    r_score AS score,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
GROUP BY r_score

UNION ALL

SELECT
    'Frequency' AS rfm_dimension,
    f_score AS score,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
GROUP BY f_score

UNION ALL

SELECT
    'Monetary' AS rfm_dimension,
    m_score AS score,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
GROUP BY m_score

ORDER BY rfm_dimension, score;

-- -------------------------------------------------
-- 1C: Segment Migration Opportunities
-- Identifies customers who are close to upgrading
-- to a better segment (e.g., one RFM point away
-- from "Champions"). These are your best targets
-- for marketing campaigns.
-- -------------------------------------------------
SELECT
    customer_id,
    customer_segment,
    r_score,
    f_score,
    m_score,
    (r_score + f_score + m_score) AS total_rfm_score,
    lifetime_revenue,
    total_transactions,
    engagement_score,
    CASE
        WHEN customer_segment = 'Loyal' AND m_score >= 4
            THEN 'Near Champion - boost frequency'
        WHEN customer_segment = 'At Risk' AND m_score >= 4
            THEN 'High-value at risk - re-engage urgently'
        WHEN customer_segment = 'New Customers' AND f_score >= 3
            THEN 'Promising new - nurture to loyal'
        WHEN customer_segment = 'Other' AND r_score >= 4
            THEN 'Recently active - convert to loyal'
        ELSE 'Standard segment action'
    END AS recommended_action
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
WHERE customer_segment IN ('Loyal', 'At Risk', 'New Customers', 'Other')
ORDER BY lifetime_revenue DESC
LIMIT 50;