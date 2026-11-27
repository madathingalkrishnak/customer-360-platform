-- =====================================================
-- Conversion Funnel Analysis
-- Purpose: Track customer journey through web engagement stages,
--          identifying where drop-offs occur.
-- Note:    Web funnel uses clickstream data only. Transaction
--          data comes from a separate system, so we track the
--          web journey up to checkout intent, then separately
--          correlate with actual purchases.
-- =====================================================

USE ROLE C360_ANALYST;
USE WAREHOUSE C360_WH;

-- -------------------------------------------------
-- 4A: Web Engagement Funnel (Clickstream Only)
-- Tracks the web journey: any activity → product views
-- → add to cart → checkout intent.
-- This measures website effectiveness independently.
-- -------------------------------------------------
SELECT
    'Web Engagement Funnel' AS funnel_name,
    SUM(CASE WHEN total_web_interactions > 0 THEN 1 ELSE 0 END) AS stage_1_web_active,
    SUM(CASE WHEN product_views > 0 THEN 1 ELSE 0 END) AS stage_2_product_views,
    SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END) AS stage_3_add_to_cart,
    SUM(CASE WHEN web_checkouts > 0 THEN 1 ELSE 0 END) AS stage_4_checkout,

    -- Stage-to-stage drop-off rates
    ROUND(100.0 * SUM(CASE WHEN product_views > 0 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN total_web_interactions > 0 THEN 1 ELSE 0 END), 0), 1)
        AS web_to_product_pct,

    ROUND(100.0 * SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN product_views > 0 THEN 1 ELSE 0 END), 0), 1)
        AS product_to_cart_pct,

    ROUND(100.0 * SUM(CASE WHEN web_checkouts > 0 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END), 0), 1)
        AS cart_to_checkout_pct,

    -- Overall web funnel conversion
    ROUND(100.0 * SUM(CASE WHEN web_checkouts > 0 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN total_web_interactions > 0 THEN 1 ELSE 0 END), 0), 1)
        AS overall_web_funnel_pct

FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED;

-- -------------------------------------------------
-- 4B: Funnel by Customer Segment
-- Shows which segments convert best at each stage.
-- -------------------------------------------------
SELECT
    customer_segment,
    COUNT(*) AS customers,
    SUM(CASE WHEN total_web_interactions > 0 THEN 1 ELSE 0 END) AS web_active,
    SUM(CASE WHEN product_views > 0 THEN 1 ELSE 0 END) AS viewed_products,
    SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END) AS added_to_cart,
    SUM(CASE WHEN web_checkouts > 0 THEN 1 ELSE 0 END) AS checked_out,

    -- Product view to cart rate
    ROUND(100.0 * SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN product_views > 0 THEN 1 ELSE 0 END), 0), 1)
        AS product_to_cart_pct,

    -- Cart to checkout rate
    ROUND(100.0 * SUM(CASE WHEN web_checkouts > 0 THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN add_to_carts > 0 THEN 1 ELSE 0 END), 0), 1)
        AS cart_to_checkout_pct

FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
GROUP BY customer_segment
ORDER BY cart_to_checkout_pct DESC;

-- -------------------------------------------------
-- 4C: Web-to-Purchase Correlation
-- Since web events and transactions are separate systems,
-- this shows the correlation between web engagement
-- depth and actual purchase behavior.
-- -------------------------------------------------
WITH engagement_buckets AS (
    SELECT
        customer_id,
        total_web_interactions,
        product_views,
        add_to_carts,
        total_purchases,
        lifetime_revenue,
        CASE
            WHEN web_checkouts > 0 THEN '4-Checkout Intent'
            WHEN add_to_carts > 0 THEN '3-Added to Cart'
            WHEN product_views > 0 THEN '2-Viewed Products'
            WHEN total_web_interactions > 0 THEN '1-Browsed Only'
            ELSE '0-No Web Activity'
        END AS web_engagement_level
    FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
)
SELECT
    web_engagement_level,
    COUNT(*) AS customer_count,
    ROUND(AVG(total_purchases), 1) AS avg_purchases,
    ROUND(AVG(lifetime_revenue), 2) AS avg_revenue,
    ROUND(SUM(lifetime_revenue), 2) AS total_revenue,
    ROUND(AVG(total_web_interactions), 0) AS avg_web_interactions
FROM engagement_buckets
GROUP BY web_engagement_level
ORDER BY web_engagement_level;

-- -------------------------------------------------
-- 4D: Cart Abandonment Analysis
-- Customers who added to cart but never reached checkout.
-- These are the highest-intent non-converters on the web.
-- -------------------------------------------------
SELECT
    customer_id,
    customer_segment,
    add_to_carts,
    product_views,
    web_checkouts,
    total_purchases,
    lifetime_revenue,
    ROUND(add_to_carts * 1.0 / NULLIF(product_views, 0) * 100, 1) AS cart_add_rate,
    CASE
        WHEN web_checkouts = 0 AND add_to_carts > 0 THEN 'Full Cart Abandoner'
        WHEN web_checkouts > 0 AND web_checkouts < add_to_carts THEN 'Partial Abandoner'
        ELSE 'Completed Checkout'
    END AS abandonment_type
FROM STAGING_CUSTOMER360.STG_MARKETING.CUSTOMER_360_UNIFIED
WHERE add_to_carts > 0
ORDER BY add_to_carts DESC
LIMIT 30;