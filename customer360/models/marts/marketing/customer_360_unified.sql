-- THE CUSTOMER 360 VIEW
-- One wide row per customer summarizing everything we know about them.
-- This is the table that powers personalization, segmentation, and CLV.

WITH transaction_metrics AS (
    SELECT
        customer_id,
        COUNT(*) AS total_transactions,
        COUNT(CASE WHEN transaction_type = 'purchase' THEN 1 END) AS total_purchases,
        COUNT(CASE WHEN transaction_type = 'refund' THEN 1 END) AS total_refunds,
        SUM(CASE WHEN transaction_type = 'purchase' AND status = 'completed' THEN total_amount ELSE 0 END) AS lifetime_revenue,
        AVG(CASE WHEN transaction_type = 'purchase' AND status = 'completed' THEN total_amount END) AS avg_order_value,
        MAX(CASE WHEN transaction_type = 'purchase' THEN event_timestamp END) AS last_purchase_at,
        MIN(CASE WHEN transaction_type = 'purchase' THEN event_timestamp END) AS first_purchase_at,
        MODE(payment_method) AS preferred_payment_method,
        MODE(product_category) AS favorite_category
    FROM {{ ref('stg_transactions') }}
    GROUP BY customer_id
),

interaction_metrics AS (
    SELECT
        customer_id,
        COUNT(*) AS total_web_interactions,
        COUNT(DISTINCT session_id) AS total_web_sessions,
        COUNT(CASE WHEN event_type = 'product_view' THEN 1 END) AS product_views,
        COUNT(CASE WHEN event_type = 'add_to_cart' THEN 1 END) AS add_to_carts,
        COUNT(CASE WHEN event_type = 'checkout_complete' THEN 1 END) AS checkouts,
        AVG(duration_seconds) AS avg_page_duration_seconds,
        MAX(event_timestamp) AS last_web_visit_at
    FROM {{ ref('stg_clickstream') }}
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
),

app_metrics AS (
    SELECT
        customer_id,
        COUNT(*) AS total_app_interactions,
        COUNT(DISTINCT session_id) AS total_app_sessions,
        COUNT(CASE WHEN event_name = 'app_crash' THEN 1 END) AS app_crashes,
        MAX(event_timestamp) AS last_app_activity_at
    FROM {{ ref('stg_app_events') }}
    GROUP BY customer_id
),

support_metrics AS (
    SELECT
        customer_id,
        COUNT(*) AS total_support_tickets,
        COUNT(CASE WHEN status = 'resolved' THEN 1 END) AS resolved_tickets,
        COUNT(CASE WHEN priority IN ('high', 'critical') THEN 1 END) AS high_priority_tickets,
        AVG(sentiment_score) AS avg_sentiment_score,
        AVG(resolution_minutes) AS avg_resolution_minutes,
        MAX(event_timestamp) AS last_support_contact_at
    FROM {{ ref('stg_support') }}
    GROUP BY customer_id
),

-- RFM scoring for segmentation
rfm AS (
    SELECT
        customer_id,
        DATEDIFF('day', last_purchase_at, CURRENT_TIMESTAMP()) AS recency_days,
        total_purchases AS frequency,
        lifetime_revenue AS monetary,
        NTILE(5) OVER (ORDER BY DATEDIFF('day', last_purchase_at, CURRENT_TIMESTAMP()) ASC) AS r_score,
        NTILE(5) OVER (ORDER BY total_purchases ASC) AS f_score,
        NTILE(5) OVER (ORDER BY lifetime_revenue ASC) AS m_score
    FROM transaction_metrics
    WHERE total_purchases > 0
)

SELECT
    dc.customer_key,
    dc.customer_id,

    -- Demographics & device
    dc.preferred_device,
    dc.preferred_browser,
    dc.last_known_state,
    dc.acquisition_source,
    dc.mobile_os,
    dc.mobile_device,
    dc.current_app_version,
    dc.first_seen_at,
    dc.last_seen_at,
    dc.customer_tenure_days,

    -- Source coverage
    dc.has_clickstream_data,
    dc.has_app_data,
    dc.has_support_data,
    dc.has_transaction_data,
    (CASE WHEN dc.has_clickstream_data THEN 1 ELSE 0 END +
     CASE WHEN dc.has_app_data THEN 1 ELSE 0 END +
     CASE WHEN dc.has_support_data THEN 1 ELSE 0 END +
     CASE WHEN dc.has_transaction_data THEN 1 ELSE 0 END) AS data_source_count,

    -- Transaction metrics
    COALESCE(tm.total_transactions, 0) AS total_transactions,
    COALESCE(tm.total_purchases, 0) AS total_purchases,
    COALESCE(tm.total_refunds, 0) AS total_refunds,
    COALESCE(tm.lifetime_revenue, 0) AS lifetime_revenue,
    tm.avg_order_value,
    tm.last_purchase_at,
    tm.first_purchase_at,
    tm.preferred_payment_method,
    tm.favorite_category,

    -- Web engagement metrics
    COALESCE(im.total_web_interactions, 0) AS total_web_interactions,
    COALESCE(im.total_web_sessions, 0) AS total_web_sessions,
    COALESCE(im.product_views, 0) AS product_views,
    COALESCE(im.add_to_carts, 0) AS add_to_carts,
    COALESCE(im.checkouts, 0) AS web_checkouts,
    im.avg_page_duration_seconds,
    im.last_web_visit_at,

    -- App engagement metrics
    COALESCE(am.total_app_interactions, 0) AS total_app_interactions,
    COALESCE(am.total_app_sessions, 0) AS total_app_sessions,
    COALESCE(am.app_crashes, 0) AS app_crashes,
    am.last_app_activity_at,

    -- Support metrics
    COALESCE(sm.total_support_tickets, 0) AS total_support_tickets,
    COALESCE(sm.resolved_tickets, 0) AS resolved_tickets,
    COALESCE(sm.high_priority_tickets, 0) AS high_priority_tickets,
    sm.avg_sentiment_score,
    sm.avg_resolution_minutes,
    sm.last_support_contact_at,

    -- RFM segmentation
    rfm.recency_days,
    rfm.r_score,
    rfm.f_score,
    rfm.m_score,
    CASE
        WHEN rfm.r_score >= 4 AND rfm.f_score >= 4 AND rfm.m_score >= 4 THEN 'Champions'
        WHEN rfm.r_score >= 3 AND rfm.f_score >= 3 THEN 'Loyal'
        WHEN rfm.r_score >= 4 AND rfm.f_score <= 2 THEN 'New Customers'
        WHEN rfm.r_score <= 2 AND rfm.f_score >= 3 THEN 'At Risk'
        WHEN rfm.r_score <= 2 AND rfm.f_score <= 2 AND rfm.m_score >= 3 THEN 'Cant Lose Them'
        WHEN rfm.r_score <= 2 AND rfm.f_score <= 2 THEN 'Lost'
        ELSE 'Other'
    END AS customer_segment,

    -- Engagement score (composite metric 0-100)
    LEAST(100, (
        COALESCE(im.total_web_sessions, 0) * 2 +
        COALESCE(am.total_app_sessions, 0) * 3 +
        COALESCE(tm.total_purchases, 0) * 10 +
        CASE WHEN sm.avg_sentiment_score > 0 THEN 15 ELSE 0 END
    )) AS engagement_score,

    CURRENT_TIMESTAMP() AS _dbt_updated_at

FROM {{ ref('dim_customer') }} dc
LEFT JOIN transaction_metrics tm ON dc.customer_id = tm.customer_id
LEFT JOIN interaction_metrics im ON dc.customer_id = im.customer_id
LEFT JOIN app_metrics am ON dc.customer_id = am.customer_id
LEFT JOIN support_metrics sm ON dc.customer_id = sm.customer_id
LEFT JOIN rfm ON dc.customer_id = rfm.customer_id