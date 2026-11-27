"""
App Events Producer — simulates mobile app user interactions.

Unlike clickstream, app users are always logged in, so customer_id is always present.
This simplifies identity resolution for this source.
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

EVENT_NAMES = [
    "screen_view",
    "app_open",
    "button_click",
    "notification_tap",
    "feature_used",
    "app_crash"
]

EVENT_WEIGHTS = [35,20,20,12,8,5]

SCREENS = ["home","search","product_detail","cart","profile","orders","wishlist","settings","notifications"]

APP_VERSIONS = ["3.2.1","3.2.0","3.1.4","3.1.0","3.0.2"]
VERSION_WEIGHTS = [40,30,15,10,5]

OS_TYPES = ["iOS","Android"]
OS_WEIGHTS = [55,45]

# Device models correlated with OS - a small but realistic detail
IOS_DEVICES = ["iPhone 15 Pro", "iPhone 15", "iPhone 14", "iPhone 13", "iPad Air"]
ANDROID_DEVICES = ["Samsung Galaxy S24", "Pixel 8", "Samsung Galaxy A54", "OnePlus 12", "Pixel 7a"]



def generate_app_event() -> dict:
    event_name = random.choices(EVENT_NAMES, weights=EVENT_WEIGHTS, k=1)[0]
    os_type = random.choices(OS_TYPES, weights=OS_WEIGHTS, k=1)[0]
    device_model = random.choice(IOS_DEVICES if os_type == "iOS" else ANDROID_DEVICES)

    event = {
        "event_id": str(uuid.uuid4()),
        "event_timestamp": datetime.now(timezone.utc).isoformat(),
        "customer_id": random.choice(CUSTOMER_IDS), # Always present - app requires login
        "event_name": event_name,
        "screen_name": random.choice(SCREENS),
        "app_version": random.choices(APP_VERSIONS, weights=VERSION_WEIGHTS, k=1)[0],
        "os": os_type,
        "device_model": device_model,
        "session_id": str(uuid.uuid4())[:8],
    }

    # Add context fields for specific events
    if event_name == "button_click":
        event["button_name"] = random.choice([
            "add_to_cart", "buy_now", "share", "like", "apply_filter", "sort_by"
        ])
    elif event_name == "feature_used":
        event["feature_name"] = random.choice([
            "barcode_scan", "ar_preview", "voice_search", "price_alert", "compare"
        ])
    elif event_name == "notification_tap":
        event["notification_type"] = random.choice([
            "promo", "order_update", "price_drop", "back_in_stock", "abandoned_cart"
        ])
    elif event_name == "app_crash":
        event["crash_reason"] = random.choice([
            "out_of_memory", "network_timeout", "null_pointer", "render_failure", "unknown"
        ])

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
    topic = TOPICS["app_events"]
    print(f"Starting app events producer → {topic}")
    print("Producing events (Ctrl+C to stop)...\n")

    events_sent = 0
    try:
        while True:
            event = generate_app_event()

            producer.produce(
                topic=topic,
                key=event["customer_id"],
                value=json.dumps(event),
                callback=delivery_report,
            )

            events_sent += 1
            if events_sent % 100 == 0:
                print(f"  Sent {events_sent} events...")

            producer.poll(0)
            time.sleep(random.uniform(0.1, 0.3))  # ~5 events/sec

    except KeyboardInterrupt:
        print(f"\nStopping. Total events sent: {events_sent}")
    finally:
        producer.flush()


if __name__ == "__main__":
    main()