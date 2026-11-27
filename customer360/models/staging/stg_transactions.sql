WITH source AS (
    SELECT * FROM {{ source('raw_transactions', 'raw_events') }}
),

parsed AS (
    SELECT
        record_content:transaction_id::STRING    AS transaction_id,
        record_content:event_timestamp::TIMESTAMP_NTZ AS event_timestamp,
        record_content:customer_id::STRING       AS customer_id,
        record_content:order_id::STRING          AS order_id,
        record_content:product_id::STRING        AS product_id,
        record_content:product_category::STRING  AS product_category,
        record_content:quantity::INT             AS quantity,
        record_content:unit_price::FLOAT         AS unit_price,
        record_content:total_amount::FLOAT       AS total_amount,
        record_content:currency::STRING          AS currency,
        record_content:payment_method::STRING    AS payment_method,
        record_content:transaction_type::STRING  AS transaction_type,
        record_content:status::STRING            AS status,
        record_content:store_id::STRING          AS store_id,

        record_metadata:partition::INT           AS _kafka_partition,
        record_metadata:offset::INT              AS _kafka_offset,
        record_metadata:CreateTime::TIMESTAMP_NTZ(3) AS _kafka_timestamp,

        ROW_NUMBER() OVER (
            PARTITION BY record_content:transaction_id::STRING
            ORDER BY record_metadata:offset::INT ASC
        ) AS _row_num

    FROM source
)

SELECT
    transaction_id,
    event_timestamp,
    customer_id,
    order_id,
    product_id,
    product_category,
    quantity,
    unit_price,
    total_amount,
    currency,
    payment_method,
    transaction_type,
    status,
    store_id,
    _kafka_partition,
    _kafka_offset,
    _kafka_timestamp
FROM parsed
WHERE _row_num = 1