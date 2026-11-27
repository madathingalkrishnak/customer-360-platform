{# 
    Custom schema name macro.
    
    Default dbt behavior: <default_schema>_<custom_schema> (e.g., STG_CORE)
    Our behavior: If a custom schema is specified, use it directly (e.g., CORE).
    If no custom schema, use the default (e.g., STG for staging models).
    
    This gives us clean schema names:
      - staging models  → STG schema (default from profile)
      - mart core       → CORE schema
      - mart marketing  → MARKETING schema
      - mart support    → SUPPORT schema
#}

{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}