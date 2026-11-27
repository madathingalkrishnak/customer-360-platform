-- Fact table: support interactions with customer dimension join.
-- INCREMENTAL: only processes new tickets since last run.

{{
    config(
        materialized='incremental',
        unique_key='ticket_key',
        incremental_strategy='merge',
        on_schema_change='append_new_columns',
        cluster_by=['customer_id', 'ticket_timestamp']
    )
}}

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.ticket_id']) }} AS ticket_key,
    dc.customer_key,
    s.ticket_id,
    s.event_timestamp AS ticket_timestamp,
    s.customer_id,
    s.channel,
    s.category,
    s.priority,
    s.subject,
    s.sentiment_score,
    s.resolution_minutes,
    s.status,
    s.agent_id,
    CURRENT_TIMESTAMP() AS _dbt_updated_at
FROM {{ ref('stg_support') }} s
LEFT JOIN {{ ref('dim_customer') }} dc ON s.customer_id = dc.customer_id

{% if is_incremental() %}
    WHERE s._kafka_timestamp > (SELECT MAX(_dbt_updated_at) FROM {{ this }})
{% endif %}