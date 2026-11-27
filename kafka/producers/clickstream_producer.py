"""
Clickstream Producer — simulates website browsing behavior.

Each event represents a user action on the website: page views,
product views, searches, add-to-cart, and checkout steps.
"""

import json
import random
import time
import uuid
from datetime import datetime, timezone

from confluent_kafka import Producer
from faker import Faker

from config import KAFKA_CONFIG, TOPICS, NUM_CUSTOMERS, NUM_PRODUCTS

fake = Faker()

# Pre-generate a stable customer pool
# Using seeds so the same customer IDs appear across all producers
random.seed(42)
CUSTOMER_IDS = [f"CUST-{i:05d}" for i in range(1, NUM_CUSTOMERS + 1)]
PRODUCT_IDS = [f"PROD-{i:04d}" for i in range(1, NUM_PRODUCTS + 1)]

EVENT_TYPES = [
    "page_view",       # 40% — most common
    "product_view",    # 25%
    "search",          # 15%
    "add_to_cart",     # 10%
    "remove_from_cart", # 5%
    "checkout_start",   # 3%
    "checkout_complete", # 2%
]
EVENT_WEIGHTS = [40, 25, 15, 10, 5, 3, 2]

PAGES = ["/", "/products", "/categories", "/deals", "/account", "/cart", "/checkout"]
DEVICES = ["desktop", "mobile", "tablet"]
BROWSERS = ["Chrome", "Safari", "Firefox", "Edge"]
REFERRERS = ["google", "facebook", "instagram", "direct", "email_campaign", "affiliate"]


def generate_clickstream_event() -> dict:
    """Generate a single clickstream event.

    Design decisions:
    - 70% of events have a customer_id (logged-in users)
    - 30% only have session_id (anonymous) — creates an identity
      resolution problem for the dbt layer to solve
    - Events are weighted by realistic frequency (page_view >> checkout)
    """
    event_type = random.choices(EVENT_TYPES, weights=EVENT_WEIGHTS, k=1)[0]

    # Identity: 70% known, 30% anonymous
    is_identified = random.random() < 0.70
    customer_id = random.choice(CUSTOMER_IDS) if is_identified else None

    event = {
        "event_id": str(uuid.uuid4()),
        "event_timestamp": datetime.now(timezone.utc).isoformat(),
        "event_type": event_type,
        "session_id": str(uuid.uuid4())[:8],  # Short session ID
        "customer_id": customer_id,
        "page_url": random.choice(PAGES),
        "referrer": random.choice(REFERRERS),
        "device_type": random.choice(DEVICES),
        "browser": random.choice(BROWSERS),
        "ip_address": fake.ipv4(),
        "geo_country": "US",
        "geo_state": fake.state_abbr(),
        "duration_seconds": random.randint(1, 300) if event_type == "page_view" else None,
    }

    # Add context-specific fields based on event type
    if event_type == "product_view":
        event["product_id"] = random.choice(PRODUCT_IDS)
    elif event_type == "search":
        event["search_query"] = fake.bs()  # Generates business jargon as search terms
    elif event_type in ("add_to_cart", "remove_from_cart"):
        event["product_id"] = random.choice(PRODUCT_IDS)
        event["quantity"] = random.randint(1, 5)
    elif event_type == "checkout_complete":
        event["order_id"] = f"ORD-{uuid.uuid4().hex[:8].upper()}"
        event["order_total"] = round(random.uniform(10.0, 500.0), 2)

    return event


def delivery_report(err, msg):
    """Callback for producer delivery confirmation."""
    if err is not None:
        print(f"  FAILED: {err}")
    # Uncomment for verbose logging:
    # else:
    #     print(f"  Delivered to {msg.topic()} [{msg.partition()}] @ offset {msg.offset()}")


def main():
    producer = Producer(KAFKA_CONFIG)
    topic = TOPICS["clickstream"]
    print(f"Starting clickstream producer → {topic}")
    print(f"Producing events (Ctrl+C to stop)...\n")

    events_sent = 0
    try:
        while True:
            event = generate_clickstream_event()

            # Use customer_id as the partition key (or session_id if anonymous)
            # This ensures all events for the same customer go to the same partition
            key = event.get("customer_id") or event["session_id"]

            producer.produce(
                topic=topic,
                key=key,
                value=json.dumps(event),
                callback=delivery_report,
            )

            events_sent += 1
            if events_sent % 100 == 0:
                print(f"  Sent {events_sent} events...")

            # Flush periodically to actually send the batched messages
            producer.poll(0)

            # Simulate realistic rate: ~10 events/second
            time.sleep(random.uniform(0.05, 0.15))

    except KeyboardInterrupt:
        print(f"\nStopping. Total events sent: {events_sent}")
    finally:
        # Wait for any outstanding messages to be delivered
        producer.flush()


if __name__ == "__main__":
    main()