"""
Transactions Producer — simulates purchase, refund, and exchange events.

This is the most business-critical source. Transaction data feeds directly
into revenue metrics, CLV calculations, and RFM segmentation in the
Customer 360 model.
"""

import json
import random
import time
import uuid
from datetime import datetime, timezone

import numpy as np
from confluent_kafka import Producer
from faker import Faker

from config import KAFKA_CONFIG, TOPICS, NUM_CUSTOMERS, NUM_PRODUCTS

fake = Faker()
random.seed(42)
np.random.seed(42)
CUSTOMER_IDS = [f"CUST-{i:05d}" for i in range(1, NUM_CUSTOMERS + 1)]
PRODUCT_IDS = [f"PROD-{i:04d}" for i in range(1, NUM_PRODUCTS + 1)]

TRANSACTION_TYPES = ["purchase", "refund", "exchange"]
TRANSACTION_WEIGHTS = [85, 10, 5]

PAYMENT_METHODS = ["credit_card", "debit_card", "paypal", "apple_pay"]
PAYMENT_WEIGHTS = [45, 25, 20, 10]

PRODUCT_CATEGORIES = ["electronics", "clothing", "home", "beauty", "sports", "books", "grocery", "toys"]


def generate_transaction_event() -> dict:
    transaction_type = random.choices(TRANSACTION_TYPES, weights=TRANSACTION_WEIGHTS, k=1)[0]

    # Price follows a log-normal distribution: many cheap items, few expensive ones
    # mean=3.5, sigma=0.8 gives a median around $33, with a tail up to ~$500
    unit_price = round(float(np.random.lognormal(mean=3.5, sigma=0.8)), 2)
    unit_price = min(unit_price, 999.99)

    quantity = random.choices(
        [1, 2, 3, 4, 5],
        weights=[60, 20, 10, 5, 5],  # Most orders are single-item
        k=1
    )[0]
    total_amount = round(unit_price * quantity, 2)

    # Status depends on transaction type
    if transaction_type == "purchase":
        status = random.choices(["completed", "pending", "failed"], weights=[92, 5, 3], k=1)[0]
    elif transaction_type == "refund":
        status = random.choices(["completed", "pending"], weights=[80, 20], k=1)[0]
    else:  # exchange
        status = random.choices(["completed", "pending"], weights=[70, 30], k=1)[0]

    # Refunds are negative amounts
    if transaction_type == "refund":
        total_amount = -total_amount

    event = {
        "transaction_id": f"TXN-{uuid.uuid4().hex[:8].upper()}",
        "event_timestamp": datetime.now(timezone.utc).isoformat(),
        "customer_id": random.choice(CUSTOMER_IDS),
        "order_id": f"ORD-{uuid.uuid4().hex[:8].upper()}",
        "product_id": random.choice(PRODUCT_IDS),
        "product_category": random.choice(PRODUCT_CATEGORIES),
        "quantity": quantity,
        "unit_price": unit_price,
        "total_amount": total_amount,
        "currency": "USD",
        "payment_method": random.choices(PAYMENT_METHODS, weights=PAYMENT_WEIGHTS, k=1)[0],
        "transaction_type": transaction_type,
        "status": status,
        "store_id": random.choice([f"STORE-{i:03d}" for i in range(1, 6)]),  # 5 stores
    }

    return event


def delivery_report(err, msg):
    if err is not None:
        print(f"  FAILED: {err}")


def main():
    producer = Producer(KAFKA_CONFIG)
    topic = TOPICS["transactions"]
    print(f"Starting transactions producer → {topic}")
    print("Producing events (Ctrl+C to stop)...\n")

    events_sent = 0
    try:
        while True:
            event = generate_transaction_event()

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
            time.sleep(random.uniform(0.2, 0.5))  # ~3 events/sec

    except KeyboardInterrupt:
        print(f"\nStopping. Total events sent: {events_sent}")
    finally:
        producer.flush()


if __name__ == "__main__":
    main()