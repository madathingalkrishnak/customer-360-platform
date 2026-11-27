-- =====================================================
-- Churn Risk Analysis
-- Purpose: Score customers on likelihood of churning using
--          behavioral signals across all touchpoints.
-- Method:  Weighted scoring model combining recency,
--          engagement decline, support sentiment, and
--          channel activity gaps.
-- =====================================================

USE ROLE C360_ANALYST;
USE WAREHOUSE C360_WH;

-- -------------------------------------------------
-- 3A: Churn Risk Scoring Model
-- Combines multiple signals into a single risk score.
-- Higher score = higher risk of churning.
-- -------------------------------------------------
WITH churn_signals AS (
    SELECT
        customer_id,
        customer_segment,
        lifetime_revenue,
        r_score,
        f_score,
        m_score,
        total_purchases,
        total_support_tickets,
        avg_sentiment_score,
        high_priority_tickets,
        data_source_count,

        -- Signal 1: Recency risk (inverted r_score, 0-100 scale)
        -- Low recency = high churn risk
        (5 - r_score) * 20 AS recency_risk,

        -- Signal 2: Low frequency risk
        -- Customers who buy rarely are easier to lose
        (5 - f_score) * 15 AS frequency_risk,

        -- Signal 3: Support sentiment risk
        -- Negative sentiment correlates with churn
        CASE
            WHEN avg_sentiment_score IS NULL THEN 25  -- No support data = unknown risk
            WHEN avg_sentiment_score < -0.5 THEN 50
            WHEN avg_sentiment_score < -0.2 THEN 35
            WHEN avg_sentiment_score < 0 THEN 20
            ELSE 5
        END AS sentiment_risk,

        -- Signal 4: High-priority ticket risk
        -- Unresolved escalations drive churn
        CASE
            WHEN high_priority_tickets >= 3 THEN 40
            WHEN high_priority_tickets >= 2 THEN 25
            WHEN high_priority_tickets >= 1 THEN 10
            ELSE 0
        END AS escalation_risk,

        -- Signal 5: Channel disengagement
        -- Fewer active channels = less sticky
        CASE
            WHEN data_source_count <= 2 THEN 20
            WHEN data_source_count = 3 THEN 10
            ELSE 0
        END AS channel_risk

    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE lifetime_revenue > 0
)
SELECT
    customer_id,
    customer_segment,
    lifetime_revenue,
    r_score,
    avg_sentiment_score,
    high_priority_tickets,
    data_source_count,
    recency_risk,
    frequency_risk,
    sentiment_risk,
    escalation_risk,
    channel_risk,
    -- Composite churn risk score (0-100 scale, higher = riskier)
    LEAST(
        recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk,
        100
    ) AS churn_risk_score,
    -- Risk category
    CASE
        WHEN recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk >= 80 THEN 'Critical'
        WHEN recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk >= 60 THEN 'High'
        WHEN recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk >= 40 THEN 'Medium'
        ELSE 'Low'
    END AS risk_category
FROM churn_signals
ORDER BY churn_risk_score DESC
LIMIT 50;

-- -------------------------------------------------
-- 3B: Churn Risk Distribution by Segment
-- Shows which segments have the highest concentration
-- of at-risk customers. Guides intervention strategy.
-- -------------------------------------------------
WITH churn_scored AS (
    SELECT
        customer_id,
        customer_segment,
        lifetime_revenue,
        (5 - r_score) * 20 AS recency_risk,
        (5 - f_score) * 15 AS frequency_risk,
        CASE
            WHEN avg_sentiment_score IS NULL THEN 25
            WHEN avg_sentiment_score < -0.5 THEN 50
            WHEN avg_sentiment_score < -0.2 THEN 35
            WHEN avg_sentiment_score < 0 THEN 20
            ELSE 5
        END AS sentiment_risk,
        CASE
            WHEN high_priority_tickets >= 3 THEN 40
            WHEN high_priority_tickets >= 2 THEN 25
            WHEN high_priority_tickets >= 1 THEN 10
            ELSE 0
        END AS escalation_risk,
        CASE
            WHEN data_source_count <= 2 THEN 20
            WHEN data_source_count = 3 THEN 10
            ELSE 0
        END AS channel_risk
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE lifetime_revenue > 0
),
with_scores AS (
    SELECT
        *,
        LEAST(recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk, 100) AS churn_risk_score,
        CASE
            WHEN recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk >= 80 THEN 'Critical'
            WHEN recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk >= 60 THEN 'High'
            WHEN recency_risk + frequency_risk + sentiment_risk + escalation_risk + channel_risk >= 40 THEN 'Medium'
            ELSE 'Low'
        END AS risk_category
    FROM churn_scored
)
SELECT
    customer_segment,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN risk_category = 'Critical' THEN 1 ELSE 0 END) AS critical_count,
    SUM(CASE WHEN risk_category = 'High' THEN 1 ELSE 0 END) AS high_count,
    SUM(CASE WHEN risk_category = 'Medium' THEN 1 ELSE 0 END) AS medium_count,
    SUM(CASE WHEN risk_category = 'Low' THEN 1 ELSE 0 END) AS low_count,
    ROUND(AVG(churn_risk_score), 1) AS avg_risk_score,
    ROUND(SUM(lifetime_revenue), 2) AS revenue_at_risk
FROM with_scores
GROUP BY customer_segment
ORDER BY avg_risk_score DESC;

-- -------------------------------------------------
-- 3C: Revenue at Risk by Churn Category
-- The executive summary: how much revenue could we
-- lose at each risk level?
-- -------------------------------------------------
WITH churn_scored AS (
    SELECT
        customer_id,
        lifetime_revenue,
        LEAST(
            (5 - r_score) * 20
            + (5 - f_score) * 15
            + CASE
                WHEN avg_sentiment_score IS NULL THEN 25
                WHEN avg_sentiment_score < -0.5 THEN 50
                WHEN avg_sentiment_score < -0.2 THEN 35
                WHEN avg_sentiment_score < 0 THEN 20
                ELSE 5
              END
            + CASE
                WHEN high_priority_tickets >= 3 THEN 40
                WHEN high_priority_tickets >= 2 THEN 25
                WHEN high_priority_tickets >= 1 THEN 10
                ELSE 0
              END
            + CASE
                WHEN data_source_count <= 2 THEN 20
                WHEN data_source_count = 3 THEN 10
                ELSE 0
              END,
            100
        ) AS churn_risk_score
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
    WHERE lifetime_revenue > 0
)
SELECT
    CASE
        WHEN churn_risk_score >= 80 THEN 'Critical'
        WHEN churn_risk_score >= 60 THEN 'High'
        WHEN churn_risk_score >= 40 THEN 'Medium'
        ELSE 'Low'
    END AS risk_category,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers,
    ROUND(SUM(lifetime_revenue), 2) AS total_revenue_at_risk,
    ROUND(100.0 * SUM(lifetime_revenue) / SUM(SUM(lifetime_revenue)) OVER (), 1) AS pct_of_revenue,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue
FROM churn_scored
GROUP BY risk_category
ORDER BY
    CASE risk_category
        WHEN 'Critical' THEN 1
        WHEN 'High' THEN 2
        WHEN 'Medium' THEN 3
        ELSE 4
    END;