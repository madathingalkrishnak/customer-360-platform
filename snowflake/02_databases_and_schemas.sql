-- Each layer gets its own database. This is cleaner than schemas-within-one-database
-- because it gives you independent access control per layer.

CREATE DATABASE IF NOT EXISTS RAW_CUSTOMER360
  COMMENT = 'Bronze layer: raw events from Kafka, untransformed';

CREATE DATABASE IF NOT EXISTS STAGING_CUSTOMER360
  COMMENT = 'Silver layer: cleaned, deduplicated, type-cast by dbt';

CREATE DATABASE IF NOT EXISTS ANALYTICS_CUSTOMER360
  COMMENT = 'Gold layer: dimensional model, Customer 360 views, served to BI tools';


-- Raw: one schema per source system
CREATE SCHEMA IF NOT EXISTS RAW_CUSTOMER360.CLICKSTREAM;
CREATE SCHEMA IF NOT EXISTS RAW_CUSTOMER360.APP_EVENTS;
CREATE SCHEMA IF NOT EXISTS RAW_CUSTOMER360.SUPPORT;
CREATE SCHEMA IF NOT EXISTS RAW_CUSTOMER360.TRANSACTIONS;

-- Staging: single schema, dbt manages the models
CREATE SCHEMA IF NOT EXISTS STAGING_CUSTOMER360.STG;

-- Analytics: organized by business domain
CREATE SCHEMA IF NOT EXISTS ANALYTICS_CUSTOMER360.CORE;        -- dimensions + facts
CREATE SCHEMA IF NOT EXISTS ANALYTICS_CUSTOMER360.MARKETING;    -- segmentation, CLV, campaigns
CREATE SCHEMA IF NOT EXISTS ANALYTICS_CUSTOMER360.SUPPORT;      -- support analytics

-- Check your databases exist
SHOW DATABASES LIKE '%CUSTOMER360%';

-- Check schemas
SHOW SCHEMAS IN DATABASE RAW_CUSTOMER360;

-- Check tables
SHOW TABLES IN SCHEMA RAW_CUSTOMER360.CLICKSTREAM;