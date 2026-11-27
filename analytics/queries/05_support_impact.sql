-- =====================================================
-- Support Impact Analysis
-- Purpose: Correlate support experiences with customer
--          purchasing behavior and satisfaction.
-- Insight: Does poor support drive lower spending?
-- =====================================================

USE ROLE C360_ANALYST;
USE WAREHOUSE C360_WH;

-- -------------------------------------------------
-- 5A: Support Volume & Sentiment by Segment
-- Which segments generate the most tickets, and how
-- do they feel about the support they're getting?
-- -------------------------------------------------
SELECT
    customer_segment,
    COUNT(*) AS total_customers,
    SUM(total_support_tickets) AS total_tickets,
    ROUND(AVG(total_support_tickets), 1) AS avg_tickets_per_customer,
    ROUND(AVG(avg_sentiment_score), 3) AS avg_sentiment,
    ROUND(AVG(avg_resolution_minutes), 0) AS avg_resolution_min,
    SUM(high_priority_tickets) AS total_high_priority,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
WHERE has_support_data = TRUE
GROUP BY customer_segment
ORDER BY avg_tickets_per_customer DESC;

-- -------------------------------------------------
-- 5B: Sentiment vs Revenue Correlation
-- Groups customers by sentiment buckets and shows
-- whether happier customers spend more.
-- -------------------------------------------------
WITH sentiment_buckets AS (
    SELECT
        customer_id,
        customer_segment,
        lifetime_revenue,
        total_purchases,
        avg_sentiment_score,
        total_support_tickets,
        CASE
            WHEN avg_sentiment_score >= 0.2 THEN 'Positive'
            WHEN avg_sentiment_score >= -0.2 THEN 'Neutral'
            WHEN avg_sentiment_score >= -0.5 THEN 'Negative'
            ELSE 'Very Negative'
        END AS sentiment_bucket
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE avg_sentiment_score IS NOT NULL
)
SELECT
    sentiment_bucket,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue,
    ROUND(AVG(total_purchases), 1) AS avg_purchases,
    ROUND(AVG(total_support_tickets), 1) AS avg_tickets,
    ROUND(SUM(lifetime_revenue), 2) AS total_revenue
FROM sentiment_buckets
GROUP BY sentiment_bucket
ORDER BY
    CASE sentiment_bucket
        WHEN 'Very Negative' THEN 1
        WHEN 'Negative' THEN 2
        WHEN 'Neutral' THEN 3
        WHEN 'Positive' THEN 4
    END;

-- -------------------------------------------------
-- 5C: Resolution Time Impact
-- Does slower resolution lead to lower spending?
-- Groups by resolution time buckets.
-- -------------------------------------------------
WITH resolution_buckets AS (
    SELECT
        customer_id,
        lifetime_revenue,
        total_purchases,
        avg_resolution_minutes,
        avg_sentiment_score,
        CASE
            WHEN avg_resolution_minutes <= 30 THEN '1-Fast (<=30 min)'
            WHEN avg_resolution_minutes <= 60 THEN '2-Standard (31-60 min)'
            WHEN avg_resolution_minutes <= 120 THEN '3-Slow (61-120 min)'
            ELSE '4-Very Slow (>120 min)'
        END AS resolution_bucket
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE avg_resolution_minutes IS NOT NULL
)
SELECT
    resolution_bucket,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue,
    ROUND(AVG(total_purchases), 1) AS avg_purchases,
    ROUND(AVG(avg_sentiment_score), 3) AS avg_sentiment,
    ROUND(AVG(avg_resolution_minutes), 0) AS avg_resolution_min
FROM resolution_buckets
GROUP BY resolution_bucket
ORDER BY resolution_bucket;

-- -------------------------------------------------
-- 5D: Escalation Impact on Customer Value
-- Customers with high-priority tickets vs those without.
-- Shows the cost of escalations in revenue terms.
-- -------------------------------------------------
SELECT
    CASE
        WHEN high_priority_tickets = 0 THEN 'No Escalations'
        WHEN high_priority_tickets = 1 THEN '1 Escalation'
        WHEN high_priority_tickets >= 2 THEN '2+ Escalations'
    END AS escalation_group,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue,
    ROUND(AVG(total_purchases), 1) AS avg_purchases,
    ROUND(AVG(avg_sentiment_score), 3) AS avg_sentiment,
    ROUND(AVG(engagement_score), 1) AS avg_engagement
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
WHERE has_support_data = TRUE
GROUP BY escalation_group
ORDER BY escalation_group;