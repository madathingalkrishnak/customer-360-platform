WITH source AS (
    SELECT * FROM {{ source('raw_app_events', 'raw_events') }}
),

parsed AS (
    SELECT
        record_content:event_id::STRING          AS event_id,
        record_content:event_timestamp::TIMESTAMP_NTZ AS event_timestamp,
        record_content:customer_id::STRING       AS customer_id,
        record_content:event_name::STRING        AS event_name,
        record_content:screen_name::STRING       AS screen_name,
        record_content:app_version::STRING       AS app_version,
        record_content:os::STRING                AS os,
        record_content:device_model::STRING      AS device_model,
        record_content:session_id::STRING        AS session_id,
        record_content:button_name::STRING       AS button_name,
        record_content:feature_name::STRING      AS feature_name,
        record_content:notification_type::STRING AS notification_type,
        record_content:crash_reason::STRING      AS crash_reason,

        record_metadata:partition::INT           AS _kafka_partition,
        record_metadata:offset::INT              AS _kafka_offset,
        record_metadata:CreateTime::TIMESTAMP_NTZ(3) AS _kafka_timestamp,

        ROW_NUMBER() OVER (
            PARTITION BY record_content:event_id::STRING
            ORDER BY record_metadata:offset::INT ASC
        ) AS _row_num

    FROM source
)

SELECT
    event_id,
    event_timestamp,
    customer_id,
    event_name,
    screen_name,
    app_version,
    os,
    device_model,
    session_id,
    button_name,
    feature_name,
    notification_type,
    crash_reason,
    _kafka_partition,
    _kafka_offset,
    _kafka_timestamp
FROM parsed
WHERE _row_num = 1