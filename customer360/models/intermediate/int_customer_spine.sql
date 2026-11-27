-- The customer spine: a single, deduplicated list of every customer
-- across all four sources. This is the foundation of Customer 360 —
-- one row per customer, with the earliest and latest activity timestamps.

WITH all_customers AS (
    SELECT DISTINCT customer_id
    FROM {{ ref('stg_clickstream') }}
    WHERE customer_id IS NOT NULL

    UNION

    SELECT DISTINCT customer_id
    FROM {{ ref('stg_app_events') }}

    UNION

    SELECT DISTINCT customer_id
    FROM {{ ref('stg_support') }}

    UNION

    SELECT DISTINCT customer_id
    FROM {{ ref('stg_transactions') }}
),

clickstream_check AS (
    SELECT DISTINCT customer_id FROM {{ ref('stg_clickstream') }} WHERE customer_id IS NOT NULL
),
app_check AS (
    SELECT DISTINCT customer_id FROM {{ ref('stg_app_events') }}
),
support_check AS (
    SELECT DISTINCT customer_id FROM {{ ref('stg_support') }}
),
transaction_check AS (
    SELECT DISTINCT customer_id FROM {{ ref('stg_transactions') }}
)

SELECT
    a.customer_id AS customer_id,
    cc.customer_id IS NOT NULL AS has_clickstream_data,
    ac.customer_id IS NOT NULL AS has_app_data,
    sc.customer_id IS NOT NULL AS has_support_data,
    tc.customer_id IS NOT NULL AS has_transaction_data
FROM all_customers a
LEFT JOIN clickstream_check cc ON a.customer_id = cc.customer_id
LEFT JOIN app_check ac ON a.customer_id = ac.customer_id
LEFT JOIN support_check sc ON a.customer_id = sc.customer_id
LEFT JOIN transaction_check tc ON a.customer_id = tc.customer_id