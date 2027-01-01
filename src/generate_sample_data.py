"""Generate a realistic SaaS subscription dataset for the revenue warehouse.

Creates five CSVs in data/csv that mirror the star schema in
sql/01_create_star_schema.sql. Deterministic: the same seed always produces
the same data, so dashboard screenshots stay reproducible.

Usage:
    python src/generate_sample_data.py
"""

from __future__ import annotations

import csv
import random
from datetime import date
from pathlib import Path

SEED = 42
MONTHS = 24
START_YEAR, START_MONTH = 2024, 1
OUT_DIR = Path("data/csv")

REGIONS = [
    ("North America", "United States", "NA Enterprise"),
    ("North America", "Canada", "NA Enterprise"),
    ("EMEA", "United Kingdom", "EMEA Team"),
    ("EMEA", "Germany", "EMEA Team"),
    ("APAC", "Australia", "APAC Team"),
    ("APAC", "Singapore", "APAC Team"),
]

CHANNELS = [
    ("Paid Search", "Inbound"),
    ("Organic", "Inbound"),
    ("Outbound SDR", "Outbound"),
    ("Partner Referral", "Partner"),
    ("Self-Serve Trial", "Self-Serve"),
]

PLANS = [
    ("Starter Monthly", "Starter", "Monthly", 49.00),
    ("Starter Annual", "Starter", "Annual", 41.00),
    ("Growth Monthly", "Growth", "Monthly", 199.00),
    ("Growth Annual", "Growth", "Annual", 166.00),
    ("Scale Monthly", "Scale", "Monthly", 499.00),
    ("Scale Annual", "Scale", "Annual", 416.00),
    ("Enterprise Annual", "Enterprise", "Annual", 1999.00),
]

PLAN_WEIGHTS = {
    "SMB": [0.30, 0.20, 0.22, 0.14, 0.08, 0.04, 0.02],
    "Mid-Market": [0.05, 0.05, 0.25, 0.20, 0.22, 0.13, 0.10],
    "Enterprise": [0.00, 0.00, 0.05, 0.05, 0.20, 0.20, 0.50],
}

INDUSTRIES = ["SaaS", "Retail", "Financial Services", "Healthcare",
              "Manufacturing", "Media", "Logistics"]

CHURN_PROB = {"Starter": 0.030, "Growth": 0.018, "Scale": 0.010, "Enterprise": 0.005}

COMPANY_PREFIX = ["Northwind", "Vertex", "Lumen", "Bright", "Cobalt", "Harbor",
                  "Summit", "Aster", "Nimbus", "Meridian", "Beacon", "Cedar",
                  "Orbit", "Pioneer", "Quartz", "Ridge", "Solstice", "Tandem"]
COMPANY_SUFFIX = ["Labs", "Systems", "Group", "Digital", "Analytics", "Partners",
                  "Works", "Technologies", "Collective", "Holdings"]


def month_key(index: int) -> tuple[int, int]:
    """Convert a 0-based month offset into (year, month)."""
    total = (START_YEAR * 12 + START_MONTH - 1) + index
    return total // 12, total % 12 + 1


def write_csv(path: Path, header: list[str], rows: list[list]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)
    print(f"wrote {len(rows):>5} rows -> {path}")


def main() -> None:
    rng = random.Random(SEED)

    write_csv(OUT_DIR / "dim_region.csv",
              ["region", "country", "sales_team"],
              [list(r) for r in REGIONS])
    write_csv(OUT_DIR / "dim_channel.csv",
              ["channel", "channel_type"],
              [list(c) for c in CHANNELS])
    write_csv(OUT_DIR / "dim_plan.csv",
              ["plan_name", "plan_tier", "billing_frequency", "list_price_monthly"],
              [list(p) for p in PLANS])

    customer_rows = []
    customers = []
    used_names: set[str] = set()

    for i in range(90):
        segment = rng.choices(["SMB", "Mid-Market", "Enterprise"],
                              weights=[0.55, 0.30, 0.15])[0]
        plan_index = rng.choices(range(len(PLANS)), weights=PLAN_WEIGHTS[segment])[0]
        plan_name, plan_tier, billing, price = PLANS[plan_index]

        signup_offset = min(int(rng.triangular(0, MONTHS - 1, 4)), MONTHS - 1)
        year, month = month_key(signup_offset)

        name = f"{rng.choice(COMPANY_PREFIX)} {rng.choice(COMPANY_SUFFIX)}"
        while name in used_names:
            name = f"{rng.choice(COMPANY_PREFIX)} {rng.choice(COMPANY_SUFFIX)}"
        used_names.add(name)

        region, country, _ = rng.choice(REGIONS)
        channel, _ = rng.choice(CHANNELS)

        customer_id = f"CUST-{1000 + i}"
        customer_rows.append([
            customer_id, name, date(year, month, 1).isoformat(),
            segment, rng.choice(INDUSTRIES), region, channel,
        ])
        customers.append({
            "customer_id": customer_id,
            "signup_offset": signup_offset,
            "plan_name": plan_name,
            "plan_tier": plan_tier,
            "mrr": float(price),
            "churn_multiplier": rng.uniform(0.6, 1.6),
        })

    write_csv(OUT_DIR / "dim_customer.csv",
              ["customer_id", "customer_name", "signup_date", "segment",
               "industry", "region", "channel"],
              customer_rows)

    fact_rows = []
    for customer in customers:
        mrr = customer["mrr"]
        active = True
        for offset in range(customer["signup_offset"], MONTHS):
            if not active:
                break
            year, month = month_key(offset)
            date_key = year * 100 + month

            new_mrr = expansion = contraction = 0.0
            if offset == customer["signup_offset"]:
                new_mrr = mrr
            else:
                roll = rng.random()
                if roll < 0.10:
                    expansion = round(mrr * rng.uniform(0.05, 0.25), 2)
                    mrr += expansion
                elif roll < 0.16:
                    contraction = round(mrr * rng.uniform(0.05, 0.20), 2)
                    mrr -= contraction

                chance = CHURN_PROB[customer["plan_tier"]] * customer["churn_multiplier"]
                if rng.random() < chance:
                    churn = round(mrr, 2)
                    fact_rows.append([date_key, customer["customer_id"],
                                      customer["plan_name"], 0, 0, 0, churn, 0, 0])
                    active = False
                    continue

            fact_rows.append([
                date_key, customer["customer_id"], customer["plan_name"],
                round(new_mrr, 2), round(expansion, 2), round(contraction, 2),
                0, round(mrr, 2), 1 if active else 0,
            ])

    write_csv(OUT_DIR / "fact_mrr_movements.csv",
              ["date_key", "customer_id", "plan_name", "new_mrr", "expansion_mrr",
               "contraction_mrr", "churn_mrr", "mrr_balance", "is_active"],
              fact_rows)


if __name__ == "__main__":
    main()
