"""Shared configuration for all data producers."""

KAFKA_CONFIG = {
    "bootstrap.servers": "localhost:9092",
    "client.id": "c360-producer",
}

TOPICS = {
    "clickstream": "c360.clickstream",
    "app_events": "c360.app_events",
    "support": "c360.support_interactions",
    "transactions": "c360.transactions",
}

# Simulated customer pool — a fixed set so the same customers
# appear across all four sources (which is the whole point of Customer 360)
NUM_CUSTOMERS = 500
NUM_PRODUCTS = 100