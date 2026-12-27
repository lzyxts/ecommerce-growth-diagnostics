"""Write a small synthetic dataset in the same format as the Kaggle CSVs.

It exists only to test the SQL end to end without downloading several GB. The numbers mean
nothing; never put sample results in the README.

    python scripts/make_sample_data.py            # 3,000 users over 8 weeks
    python scripts/make_sample_data.py --users 20000
"""

import argparse
import csv
import random
import uuid
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

CATEGORIES = {
    "electronics.smartphone": (150, 900),
    "electronics.audio.headphone": (20, 250),
    "appliances.kitchen.refrigerators": (300, 1500),
    "computers.notebook": (400, 2000),
    "apparel.shoes": (25, 150),
    None: (5, 80),  # events with a missing category_code
}
BRANDS = ["samsung", "apple", "xiaomi", "huawei", "lg", "sony", None]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--users", type=int, default=3000)
    parser.add_argument("--weeks", type=int, default=8)
    parser.add_argument("--seed", type=int, default=7)
    args = parser.parse_args()

    rng = random.Random(args.seed)
    start = datetime(2019, 10, 1)  # a Tuesday, so the first week is partial, as in the real data
    days = args.weeks * 7
    products = [
        (100000 + i, cat, rng.choice(BRANDS), round(rng.uniform(*price_range), 2))
        for i, (cat, price_range) in enumerate(rng.choices(list(CATEGORIES.items()), k=400))
    ]

    rows = []
    for user_id in range(500000000, 500000000 + args.users):
        first_day = rng.randrange(days)
        loyalty = rng.random()  # drives how often a user comes back
        day = first_day
        while day < days:
            session = str(uuid.UUID(int=rng.getrandbits(128)))
            ts = start + timedelta(days=day, seconds=rng.randrange(86400))
            for _ in range(rng.randint(1, 6)):
                pid, cat, brand, price = rng.choice(products)
                cat_id = 2050000000000000000 + list(CATEGORIES).index(cat)
                ts += timedelta(seconds=rng.randint(5, 300))
                events = ["view"]
                if rng.random() < 0.12:
                    events.append("cart")
                    if rng.random() < (0.45 if price < 300 else 0.25):
                        events.append("purchase")
                elif rng.random() < 0.004:
                    events.append("purchase")  # purchase with no cart event, as seen in the real data
                for ev in events:
                    ts += timedelta(seconds=rng.randint(5, 120))
                    rows.append([ts.strftime("%Y-%m-%d %H:%M:%S UTC"), ev, pid, cat_id,
                                 cat or "", brand or "", price, user_id, session])
            if rng.random() > 0.25 + 0.6 * loyalty:
                break
            day += rng.randint(1, 14)

    rows += rng.sample(rows, k=len(rows) // 200)  # a few exact duplicates to test de-duplication
    rows.sort(key=lambda r: r[0])

    out = ROOT / "data" / "sample" / "sample_events.csv"
    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["event_time", "event_type", "product_id", "category_id", "category_code",
                         "brand", "price", "user_id", "user_session"])
        writer.writerows(rows)
    print(f"wrote {len(rows):,} events for {args.users:,} users to {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
