-- Fact table: all financial transactions.
-- Joins to dim_customer for the surrogate key.
-- INCREMENTAL: only processes new rows since last run,
-- using the Kafka ingestion timestamp as the watermark.

{{
    config(
        materialized='incremental',
        unique_key='transaction_key',
        incremental_strategy='merge',
        on_schema_change='append_new_columns',
        cluster_by=['customer_id', 'transaction_timestamp']
    )
}}

SELECT
    {{ dbt_utils.generate_surrogate_key(['t.transaction_id']) }} AS transaction_key,
    dc.customer_key,
    t.transaction_id,
    t.event_timestamp AS transaction_timestamp,
    t.customer_id,
    t.order_id,
    t.product_id,
    t.product_category,
    t.quantity,
    t.unit_price,
    t.total_amount,
    t.currency,
    t.payment_method,
    t.transaction_type,
    t.status,
    t.store_id,
    CURRENT_TIMESTAMP() AS _dbt_updated_at
FROM {{ ref('stg_transactions') }} t
LEFT JOIN {{ ref('dim_customer') }} dc ON t.customer_id = dc.customer_id

{% if is_incremental() %}
    -- Only process rows ingested after the last run.
    -- _kafka_timestamp comes from stg_transactions (extracted from RECORD_METADATA).
    WHERE t._kafka_timestamp > (SELECT MAX(_dbt_updated_at) FROM {{ this }})
{% endif %}