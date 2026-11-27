# Customer 360 Real-Time Analytics Platform

A real-time Customer 360 analytics platform that unifies customer data from four sources — web clickstream, mobile app events, support interactions, and financial transactions — into a single, comprehensive customer view using Apache Kafka, Snowflake, and dbt.

## Architecture

```
Python Producers → Apache Kafka → Kafka Connect (Snowpipe Streaming) → Snowflake → dbt → Analytics
```

### Data Flow

```
┌──────────────────────────────────────────────────────────────┐
│  Python Producers (4 streams)                                │
│  Clickstream (~10/s) │ App Events (~5/s)                     │
│  Support (~1/s)      │ Transactions (~3/s)                   │
└───────────────┬──────────────────────────────────────────────┘
                ▼
┌──────────────────────────────────────────────────────────────┐
│  Apache Kafka (Docker)                                       │
│  4 topics │ customer_id partition key │ Schema Registry       │
└───────────────┬──────────────────────────────────────────────┘
                ▼
┌──────────────────────────────────────────────────────────────┐
│  Kafka Connect (Snowpipe Streaming)                          │
│  Direct API ingestion │ ~seconds latency │ 4 parallel tasks  │
└───────────────┬──────────────────────────────────────────────┘
                ▼
┌──────────────────────────────────────────────────────────────┐
│  Snowflake                                                   │
│                                                              │
│  Bronze: RAW_CUSTOMER360 (VARIANT JSON)                      │
│      ▼                                                       │
│  Silver: Staging Views (typed, deduplicated)                  │
│      ▼                                                       │
│  Gold: Mart Tables + Customer 360 Unified View               │
│        dim_customer │ fct_interactions │ fct_transactions     │
│        fct_support_tickets │ customer_360_unified (48 cols)   │
└──────────────────────────────────────────────────────────────┘
```

## Tech Stack

| Component | Technology |
|-----------|-----------|
| Streaming | Apache Kafka (Docker Compose) |
| Ingestion | Snowpipe Streaming via Kafka Connect |
| Warehouse | Snowflake |
| Transformation | dbt 1.9.1 (dbt-snowflake adapter) |
| Data Generation | Python (confluent-kafka, NumPy) |
| Serialization | JSON |
| Authentication | RSA Key Pair (no passwords in configs) |

## Project Structure

```
customer-360-platform/
├── kafka/
│   ├── docker/
│   │   ├── docker-compose.yml        # Kafka, Zookeeper, Schema Registry, Connect
│   │   └── Dockerfile.connect        # Custom image with Snowflake connector
│   ├── producers/
│   │   ├── config.py                 # Shared Kafka configuration
│   │   ├── clickstream_producer.py   # Web clickstream events (~10/s)
│   │   ├── app_events_producer.py    # Mobile app events (~5/s)
│   │   ├── support_producer.py       # Support interactions (~1/s)
│   │   └── transactions_producer.py  # Financial transactions (~3/s)
│   └── config/
│       └── snowflake_connector.json  # Kafka Connect Snowflake sink config
├── snowflake/
│   ├── 01_warehouse_setup.sql        # Warehouse creation
│   ├── 02_databases_and_schemas.sql  # Three-database architecture
│   ├── 03_roles_and_grants.sql       # RBAC role hierarchy
│   ├── 05_kafka_connector_user.sql   # Service account with RSA auth
│   └── 07_data_governance.sql        # Object tagging & dynamic data masking
├── customer360/                      # dbt project
│   ├── dbt_project.yml
│   ├── packages.yml                  # dbt_utils dependency
│   ├── models/
│   │   ├── staging/                  # Silver layer (views)
│   │   │   ├── sources.yml           # 4 sources with freshness checks
│   │   │   ├── schema.yml            # Staging tests
│   │   │   ├── stg_clickstream.sql
│   │   │   ├── stg_app_events.sql
│   │   │   ├── stg_support.sql
│   │   │   └── stg_transactions.sql
│   │   ├── intermediate/
│   │   │   └── int_customer_spine.sql  # Ephemeral customer identity resolution
│   │   └── marts/
│   │       ├── core/                 # Dimension + fact tables
│   │       │   ├── dim_customer.sql
│   │       │   ├── fct_interactions.sql   # Incremental
│   │       │   └── fct_transactions.sql   # Incremental
│   │       ├── support/
│   │       │   └── fct_support_tickets.sql  # Incremental
│   │       └── marketing/
│   │           └── customer_360_unified.sql  # 48-column unified view
│   └── macros/
│       └── generate_schema_name.sql  # Custom schema naming override
├── analytics/
│   └── queries/
│       ├── 01_customer_segmentation.sql  # RFM segment analysis
│       ├── 02_customer_ltv.sql           # Customer lifetime value
│       ├── 03_churn_risk.sql             # Multi-signal churn scoring
│       ├── 04_funnel_analysis.sql        # Web conversion funnel
│       ├── 05_support_impact.sql         # Support-revenue correlation
│       └── 06_executive_dashboard.sql    # Executive KPIs
└── secrets/                          # Git-ignored credentials
```

## Key Features

### Real-Time Streaming Pipeline
- 4 Python producers generating realistic customer data with weighted distributions
- Kafka topics partitioned by `customer_id` for per-customer event ordering
- Snowpipe Streaming for seconds-latency ingestion (not legacy file-based loading)
- Custom Kafka Connect Docker image with Snowflake connector baked in

### dbt Transformation Layer (10 models, 38 tests)
- **Staging views** — VARIANT JSON extraction, type casting, deduplication
- **Ephemeral customer spine** — Cross-source identity resolution
- **Incremental fact tables** — Merge strategy with Kafka timestamp watermarks
- **Customer 360 unified view** — 48 columns aggregated from all sources
- **Clustering keys** — `customer_id + timestamp` for query optimization

### Customer Analytics
- **RFM Segmentation** — NTILE-based scoring into 7 named segments
- **Customer Lifetime Value** — Frequency-based CLV with multi-channel retention multiplier
- **Churn Risk Scoring** — 5-signal weighted model (recency, frequency, sentiment, escalations, channel engagement)
- **Conversion Funnel** — Web-only engagement funnel with cross-channel purchase correlation
- **Support Impact** — Sentiment-to-revenue and escalation analysis
- **Executive Dashboard** — 20-metric KPI summary with segment heatmap

### Data Governance
- **RBAC** — 3-tier role hierarchy (Admin → Transformer → Analyst)
- **RSA Key Pair Auth** — Service account for Kafka Connect (no passwords in config)
- **Object Tagging** — Sensitivity classification (PII, sensitive, internal, public)
- **Dynamic Data Masking** — Role-based masking policies (analysts see `***497`, admins see `CUST-00497`)

## Key Results

| Metric | Value |
|--------|-------|
| Customers | 500 |
| Total Revenue | $244,881 |
| Avg Order Value | $80.53 |
| Web Funnel Conversion | 17.8% |
| Cart Abandonment Rate | 71.7% |
| Highest Revenue Segment | At Risk ($73,964) |
| Multi-Channel Customers | 94.6% (all 4 channels) |
| dbt Tests Passing | 38/38 |

## Setup

### Prerequisites
- Docker & Docker Compose
- Python 3.9+ with virtual environment
- Snowflake account
- dbt 1.9.1 with dbt-snowflake adapter

### Quick Start

1. **Start Kafka infrastructure:**
   ```bash
   cd kafka/docker
   docker compose up -d
   ```

2. **Run Snowflake setup scripts** (01 through 07) in order

3. **Deploy Kafka Connect Snowflake sink:**
   ```bash
   curl -X POST http://localhost:8083/connectors \
     -H "Content-Type: application/json" \
     -d @kafka/config/snowflake_connector.json
   ```

4. **Start data producers:**
   ```bash
   cd kafka/producers
   python clickstream_producer.py &
   python app_events_producer.py &
   python support_producer.py &
   python transactions_producer.py &
   ```

5. **Run dbt transformations:**
   ```bash
   cd customer360
   dbt deps
   dbt run --full-refresh   # First run
   dbt test                 # Validate data quality
   dbt docs generate        # Generate documentation
   ```

6. **Run analytics queries** from `analytics/queries/`

## Author

**Krishna Madathingal**
MS in Data Science, Indiana University Bloomington (2024)