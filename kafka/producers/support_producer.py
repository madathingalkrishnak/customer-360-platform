"""
Support Interactions Producer — simulates customer service tickets.

Lower volume than clickstream/app, but richer per-event data.
Includes sentiment scoring and resolution tracking, which feed
directly into the Customer 360 satisfaction metrics.
"""

import json
import random
import time
import uuid
from datetime import datetime, timezone

import numpy as np
from confluent_kafka import Producer
from faker import Faker

from config import KAFKA_CONFIG, TOPICS, NUM_CUSTOMERS

fake = Faker()
random.seed(42)
np.random.seed(42)
CUSTOMER_IDS = [f"CUST-{i:05d}" for i in range(1, NUM_CUSTOMERS + 1)]

CHANNELS = ["chat", "email", "phone", "social_media"]
CHANNEL_WEIGHTS = [40, 30, 20, 10]

CATEGORIES = ["shipping", "product_issue", "billing", "account", "general"]
CATEGORY_WEIGHTS = [30, 25, 20, 15, 10]

PRIORITIES = ["low", "medium", "high", "critical"]
PRIORITY_WEIGHTS = [30, 45, 20, 5]

AGENT_IDS = [f"AGENT-{i:03d}" for i in range(1, 21)]  # 20 support agents

# Resolution time ranges by channel (in minutes)
RESOLUTION_RANGES = {
    "chat": (5, 30),
    "phone": (10, 45),
    "email": (60, 1440),       # 1 hour to 24 hours
    "social_media": (30, 480),  # 30 min to 8 hours
}


def generate_support_event() -> dict:
    channel = random.choices(CHANNELS, weights=CHANNEL_WEIGHTS, k=1)[0]
    category = random.choices(CATEGORIES, weights=CATEGORY_WEIGHTS, k=1)[0]
    priority = random.choices(PRIORITIES, weights=PRIORITY_WEIGHTS, k=1)[0]

    # Sentiment: normally distributed, skewed negative (people contact support
    # when they're unhappy). Clipped to [-1, 1].
    sentiment = round(float(np.clip(np.random.normal(loc=-0.2, scale=0.4), -1.0, 1.0)), 2)

    # Critical tickets tend to have worse sentiment
    if priority == "critical":
        sentiment = round(float(np.clip(np.random.normal(loc=-0.6, scale=0.3), -1.0, 1.0)), 2)

    # Resolution time depends on channel; 15% of tickets are unresolved
    if random.random() < 0.15:
        resolution_minutes = None
        status = "open"
    else:
        low, high = RESOLUTION_RANGES[channel]
        resolution_minutes = random.randint(low, high)
        status = "resolved"

    event = {
        "ticket_id": f"TKT-{uuid.uuid4().hex[:8].upper()}",
        "event_timestamp": datetime.now(timezone.utc).isoformat(),
        "customer_id": random.choice(CUSTOMER_IDS),
        "channel": channel,
        "category": category,
        "priority": priority,
        "subject": fake.sentence(nb_words=6),
        "sentiment_score": sentiment,
        "resolution_minutes": resolution_minutes,
        "status": status,
        "agent_id": random.choice(AGENT_IDS),
    }

    return event


def delivery_report(err, msg):
    if err is not None:
        print(f"  FAILED: {err}")


def main():
    producer = Producer(KAFKA_CONFIG)
    topic = TOPICS["support"]
    print(f"Starting support producer → {topic}")
    print("Producing events (Ctrl+C to stop)...\n")

    events_sent = 0
    try:
        while True:
            event = generate_support_event()

            producer.produce(
                topic=topic,
                key=event["customer_id"],
                value=json.dumps(event),
                callback=delivery_report,
            )

            events_sent += 1
            if events_sent % 50 == 0:
                print(f"  Sent {events_sent} events...")

            producer.poll(0)
            time.sleep(random.uniform(0.5, 1.5))  # ~1 event/sec — lower volume

    except KeyboardInterrupt:
        print(f"\nStopping. Total events sent: {events_sent}")
    finally:
        producer.flush()


if __name__ == "__main__":
    main()