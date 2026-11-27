-- Staging model: extracts and types clickstream events from raw VARIANT JSON.
-- This is where schema-on-read happens — the raw layer stores untyped JSON,
-- and this model enforces the schema.

WITH source AS (
    SELECT * FROM {{ source('raw_clickstream', 'raw_events') }}
),

parsed AS (
    SELECT
        -- Extract fields from the VARIANT column using Snowflake's colon notation
        -- Each :: cast converts the variant to a typed column
        record_content:event_id::STRING          AS event_id,
        record_content:event_timestamp::TIMESTAMP_NTZ AS event_timestamp,
        record_content:event_type::STRING        AS event_type,
        record_content:session_id::STRING        AS session_id,
        record_content:customer_id::STRING       AS customer_id,
        record_content:page_url::STRING          AS page_url,
        record_content:referrer::STRING          AS referrer,
        record_content:device_type::STRING       AS device_type,
        record_content:browser::STRING           AS browser,
        record_content:ip_address::STRING        AS ip_address,
        record_content:geo_country::STRING       AS geo_country,
        record_content:geo_state::STRING         AS geo_state,
        record_content:duration_seconds::INT     AS duration_seconds,
        record_content:product_id::STRING        AS product_id,
        record_content:search_query::STRING      AS search_query,
        record_content:quantity::INT             AS quantity,
        record_content:order_id::STRING          AS order_id,
        record_content:order_total::FLOAT        AS order_total,

        -- Kafka metadata for lineage and debugging
        record_metadata:partition::INT           AS _kafka_partition,
        record_metadata:offset::INT              AS _kafka_offset,
        record_metadata:CreateTime::TIMESTAMP_NTZ(3) AS _kafka_timestamp,

        -- Row number for deduplication: if the same event_id appears twice
        -- (producer retry, Kafka redelivery), keep only the first one
        ROW_NUMBER() OVER (
            PARTITION BY record_content:event_id::STRING
            ORDER BY record_metadata:offset::INT ASC
        ) AS _row_num

    FROM source
)

SELECT
    event_id,
    event_timestamp,
    event_type,
    session_id,
    customer_id,
    page_url,
    referrer,
    device_type,
    browser,
    ip_address,
    geo_country,
    geo_state,
    duration_seconds,
    product_id,
    search_query,
    quantity,
    order_id,
    order_total,
    _kafka_partition,
    _kafka_offset,
    _kafka_timestamp
FROM parsed
WHERE _row_num = 1    -- Deduplication: keep first occurrence only