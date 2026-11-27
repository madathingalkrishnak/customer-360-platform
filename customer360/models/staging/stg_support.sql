WITH source AS (
    SELECT * FROM {{ source('raw_support', 'raw_events') }}
),

parsed AS (
    SELECT
        record_content:ticket_id::STRING         AS ticket_id,
        record_content:event_timestamp::TIMESTAMP_NTZ AS event_timestamp,
        record_content:customer_id::STRING       AS customer_id,
        record_content:channel::STRING           AS channel,
        record_content:category::STRING          AS category,
        record_content:priority::STRING          AS priority,
        record_content:subject::STRING           AS subject,
        record_content:sentiment_score::FLOAT    AS sentiment_score,
        record_content:resolution_minutes::INT   AS resolution_minutes,
        record_content:status::STRING            AS status,
        record_content:agent_id::STRING          AS agent_id,

        record_metadata:partition::INT           AS _kafka_partition,
        record_metadata:offset::INT              AS _kafka_offset,
        record_metadata:CreateTime::TIMESTAMP_NTZ(3) AS _kafka_timestamp,

        ROW_NUMBER() OVER (
            PARTITION BY record_content:ticket_id::STRING
            ORDER BY record_metadata:offset::INT ASC
        ) AS _row_num

    FROM source
)

SELECT
    ticket_id,
    event_timestamp,
    customer_id,
    channel,
    category,
    priority,
    subject,
    sentiment_score,
    resolution_minutes,
    status,
    agent_id,
    _kafka_partition,
    _kafka_offset,
    _kafka_timestamp
FROM parsed
WHERE _row_num = 1