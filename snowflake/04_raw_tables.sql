USE ROLE C360_ADMIN;
USE WAREHOUSE C360_WH;

-- Clickstream raw table
CREATE TABLE IF NOT EXISTS RAW_CUSTOMER360.CLICKSTREAM.RAW_EVENTS (
    record_metadata VARIANT,     -- Kafka metadata (topic, partition, offset)
    record_content VARIANT,      -- The actual JSON payload from your producer
    _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- App events raw table
CREATE TABLE IF NOT EXISTS RAW_CUSTOMER360.APP_EVENTS.RAW_EVENTS (
    record_metadata VARIANT,
    record_content VARIANT,
    _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Support interactions raw table
CREATE TABLE IF NOT EXISTS RAW_CUSTOMER360.SUPPORT.RAW_EVENTS (
    record_metadata VARIANT,
    record_content VARIANT,
    _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Transactions raw table
CREATE TABLE IF NOT EXISTS RAW_CUSTOMER360.TRANSACTIONS.RAW_EVENTS (
    record_metadata VARIANT,
    record_content VARIANT,
    _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);