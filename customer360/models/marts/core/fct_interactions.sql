-- Fact table: all customer interactions across web and app, unified.
-- This is a classic "event fact" table — one row per interaction.
-- INCREMENTAL: only processes new events since last run.

{{
    config(
        materialized='incremental',
        unique_key='interaction_key',
        incremental_strategy='merge',
        on_schema_change='append_new_columns',
        cluster_by=['customer_id', 'event_timestamp']
    )
}}

WITH clickstream_events AS (
    SELECT
        event_id,
        event_timestamp,
        customer_id,
        'web' AS platform,
        event_type AS interaction_type,
        session_id,
        page_url,
        device_type,
        referrer,
        product_id,
        search_query,
        duration_seconds,
        NULL AS screen_name,
        NULL AS app_version,
        _kafka_timestamp
    FROM {{ ref('stg_clickstream') }}
    {% if is_incremental() %}
        WHERE _kafka_timestamp > (SELECT MAX(_dbt_updated_at) FROM {{ this }})
    {% endif %}
),

app_events AS (
    SELECT
        event_id,
        event_timestamp,
        customer_id,
        'mobile_app' AS platform,
        event_name AS interaction_type,
        session_id,
        NULL AS page_url,
        NULL AS device_type,
        NULL AS referrer,
        NULL AS product_id,
        NULL AS search_query,
        NULL AS duration_seconds,
        screen_name,
        app_version,
        _kafka_timestamp
    FROM {{ ref('stg_app_events') }}
    {% if is_incremental() %}
        WHERE _kafka_timestamp > (SELECT MAX(_dbt_updated_at) FROM {{ this }})
    {% endif %}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['event_id', 'platform']) }} AS interaction_key,
    event_id,
    event_timestamp,
    customer_id,
    platform,
    interaction_type,
    session_id,
    page_url,
    device_type,
    referrer,
    product_id,
    search_query,
    duration_seconds,
    screen_name,
    app_version,
    CURRENT_TIMESTAMP() AS _dbt_updated_at
FROM clickstream_events

UNION ALL

SELECT
    {{ dbt_utils.generate_surrogate_key(['event_id', 'platform']) }} AS interaction_key,
    event_id,
    event_timestamp,
    customer_id,
    platform,
    interaction_type,
    session_id,
    page_url,
    device_type,
    referrer,
    product_id,
    search_query,
    duration_seconds,
    screen_name,
    app_version,
    CURRENT_TIMESTAMP() AS _dbt_updated_at
FROM app_events