USE ROLE ACCOUNTADMIN;

-- A dedicated user for the Kafka Connector. Never use your personal
-- account for automated services — if you rotate your password,
-- the pipeline breaks. A service user isolates that risk.
CREATE USER IF NOT EXISTS KAFKA_CONNECTOR_USER
  COMMENT = 'Service account for the Snowflake Kafka Connector'
  DEFAULT_ROLE = C360_ADMIN
  DEFAULT_WAREHOUSE = C360_WH
  MUST_CHANGE_PASSWORD = FALSE;

GRANT ROLE C360_ADMIN TO USER KAFKA_CONNECTOR_USER;

ALTER USER KAFKA_CONNECTOR_USER SET RSA_PUBLIC_KEY = 'MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAk5ibAeRnW70YskvfWJUP3iZYdfLNZiPI9SczBX9Pbf/BePeBxeIeyO/+mebZZ4HfQqlN49Ky90fpOdY0J5rYqTQwncSkdzpV0HshN3C52iYR+cryOQnJN6EXLqJLYD+tDtEGXDnY8yWxk1U1exjQuvJhONNQr919OCYc+6jPB8dq8eJVNf6JF6aQ4ZVmSZqPM7ufzhbY0jOtAi2P8Lh/uwqFqfvbNz6w9qGxpXm1MI09z5wITeqE4XetRrzy+C4Kg/EQn8gLMYTYwDUDpBm3gsMSAFx9M9IXIB765t8B7mideruGyaSBvssPTDE2Bqgy3/h+LhoGqNLtAbyYHzBxyQIDAQAB%';