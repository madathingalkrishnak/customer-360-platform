-- Customer dimension: one row per customer with their latest known attributes
-- and cross-source activity flags.

WITH spine AS (
    SELECT * FROM {{ ref('int_customer_spine') }}
),

-- Get the latest device and location info from clickstream
latest_clickstream AS (
    SELECT
        customer_id,
        device_type AS preferred_device,
        browser AS preferred_browser,
        geo_state AS last_known_state,
        referrer AS acquisition_source,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY event_timestamp DESC
        ) AS rn
    FROM {{ ref('stg_clickstream') }}
    WHERE customer_id IS NOT NULL
),

-- Get the latest app info
latest_app AS (
    SELECT
        customer_id,
        os AS mobile_os,
        device_model AS mobile_device,
        app_version AS current_app_version,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY event_timestamp DESC
        ) AS rn
    FROM {{ ref('stg_app_events') }}
),

-- First seen timestamps across all sources
first_seen AS (
    SELECT
        customer_id,
        MIN(event_timestamp) AS first_seen_at
    FROM (
        SELECT customer_id, event_timestamp FROM {{ ref('stg_clickstream') }} WHERE customer_id IS NOT NULL
        UNION ALL
        SELECT customer_id, event_timestamp FROM {{ ref('stg_app_events') }}
        UNION ALL
        SELECT customer_id, event_timestamp FROM {{ ref('stg_support') }}
        UNION ALL
        SELECT customer_id, event_timestamp FROM {{ ref('stg_transactions') }}
    )
    GROUP BY customer_id
),

last_seen AS (
    SELECT
        customer_id,
        MAX(event_timestamp) AS last_seen_at
    FROM (
        SELECT customer_id, event_timestamp FROM {{ ref('stg_clickstream') }} WHERE customer_id IS NOT NULL
        UNION ALL
        SELECT customer_id, event_timestamp FROM {{ ref('stg_app_events') }}
        UNION ALL
        SELECT customer_id, event_timestamp FROM {{ ref('stg_support') }}
        UNION ALL
        SELECT customer_id, event_timestamp FROM {{ ref('stg_transactions') }}
    )
    GROUP BY customer_id
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.customer_id']) }} AS customer_key,
    s.customer_id,
    s.has_clickstream_data,
    s.has_app_data,
    s.has_support_data,
    s.has_transaction_data,
    lc.preferred_device,
    lc.preferred_browser,
    lc.last_known_state,
    lc.acquisition_source,
    la.mobile_os,
    la.mobile_device,
    la.current_app_version,
    fs.first_seen_at,
    ls.last_seen_at,
    DATEDIFF('day', fs.first_seen_at, ls.last_seen_at) AS customer_tenure_days,
    CURRENT_TIMESTAMP() AS _dbt_updated_at
FROM spine s
LEFT JOIN latest_clickstream lc ON s.customer_id = lc.customer_id AND lc.rn = 1
LEFT JOIN latest_app la ON s.customer_id = la.customer_id AND la.rn = 1
LEFT JOIN first_seen fs ON s.customer_id = fs.customer_id
LEFT JOIN last_seen ls ON s.customer_id = ls.customer_id