"""Makes a small fake dataset with the same files and columns as the Olist download.

CI uses it because the real data can't be committed. The numbers are random, so don't
read anything into results built on it.

    python scripts/make_sample_data.py --out data/sample --orders 2000
"""
import argparse
import csv
import random
from datetime import datetime, timedelta
from pathlib import Path

STATES = ["SP", "RJ", "MG", "RS", "PR", "SC", "BA", "DF", "GO", "ES"]
CITIES = {
    "SP": "sao paulo", "RJ": "rio de janeiro", "MG": "belo horizonte", "RS": "porto alegre",
    "PR": "curitiba", "SC": "florianopolis", "BA": "salvador", "DF": "brasilia",
    "GO": "goiania", "ES": "vitoria",
}
# Rough state centres (lat, lng), used to place each zip prefix for distance calculations.
STATE_CENTRES = {
    "SP": (-23.5, -46.6), "RJ": (-22.9, -43.2), "MG": (-19.9, -43.9), "RS": (-30.0, -51.2),
    "PR": (-25.4, -49.3), "SC": (-27.6, -48.5), "BA": (-12.97, -38.5), "DF": (-15.8, -47.9),
    "GO": (-16.7, -49.3), "ES": (-20.3, -40.3),
}
CATEGORIES = {
    "beleza_saude": "health_beauty", "informatica_acessorios": "computers_accessories",
    "moveis_decoracao": "furniture_decor", "esporte_lazer": "sports_leisure",
    "cama_mesa_banho": "bed_bath_table", "utilidades_domesticas": "housewares",
    "relogios_presentes": "watches_gifts", "telefonia": "telephony",
    "brinquedos": "toys", "automotivo": "auto",
}
PAYMENT_TYPES = ["credit_card", "boleto", "voucher", "debit_card"]


def uid() -> str:
    # 32 hex chars like the real ids; comes from the seeded RNG so runs are repeatable
    return f"{random.getrandbits(128):032x}"


def ts(d: datetime | None) -> str:
    return d.strftime("%Y-%m-%d %H:%M:%S") if d else ""


def write(path: Path, header: list[str], rows: list[list]) -> None:
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="data/sample")
    p.add_argument("--orders", type=int, default=2000)
    p.add_argument("--seed", type=int, default=42)
    args = p.parse_args()

    random.seed(args.seed)

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    # translation table
    write(out / "product_category_name_translation.csv",
          ["product_category_name", "product_category_name_english"],
          [[pt, en] for pt, en in CATEGORIES.items()])

    # sellers
    sellers = []
    for _ in range(60):
        st = random.choice(STATES)
        sellers.append([uid(), f"{random.randint(10000, 99999)}", CITIES[st], st])
    write(out / "olist_sellers_dataset.csv",
          ["seller_id", "seller_zip_code_prefix", "seller_city", "seller_state"], sellers)

    # products (a few without category, like the real data)
    products = []
    for _ in range(300):
        cat = random.choice(list(CATEGORIES)) if random.random() > 0.02 else ""
        products.append([uid(), cat, random.randint(20, 60), random.randint(100, 2000),
                         random.randint(1, 6), random.randint(100, 15000),
                         random.randint(10, 80), random.randint(2, 50), random.randint(10, 60)])
    write(out / "olist_products_dataset.csv",
          ["product_id", "product_category_name", "product_name_lenght",
           "product_description_lenght", "product_photos_qty", "product_weight_g",
           "product_length_cm", "product_height_cm", "product_width_cm"], products)
    prices = {p[0]: round(random.uniform(10, 400), 2) for p in products}

    # unique customers (one person can place several orders -> several customer_ids)
    people = []
    for _ in range(int(args.orders * 0.9)):
        st = random.choice(STATES)
        people.append((uid(), f"{random.randint(10000, 99999)}", CITIES[st], st))

    customers, orders, items, payments, reviews = [], [], [], [], []
    start = datetime(2017, 1, 1)
    for _ in range(args.orders):
        person = random.choice(people)
        customer_id = uid()
        customers.append([customer_id, person[0], person[1], person[2], person[3]])

        order_id = uid()
        purchase = start + timedelta(minutes=random.randint(0, 60 * 24 * 600))
        status = random.choices(["delivered", "shipped", "canceled", "invoiced"],
                                weights=[94, 3, 2, 1])[0]
        approved = purchase + timedelta(hours=random.randint(0, 48))
        carrier = approved + timedelta(days=random.randint(1, 5)) if status in ("delivered", "shipped") else None
        estimated = purchase + timedelta(days=random.randint(15, 35))
        delivered = (carrier + timedelta(days=random.randint(2, 30))
                     if status == "delivered" and carrier else None)
        orders.append([order_id, customer_id, status, ts(purchase), ts(approved), ts(carrier),
                       ts(delivered), estimated.strftime("%Y-%m-%d 00:00:00")])

        total = 0.0
        for n in range(1, random.choices([1, 2, 3], weights=[85, 12, 3])[0] + 1):
            prod = random.choice(products)[0]
            freight = round(random.uniform(5, 40), 2)
            total += prices[prod] + freight
            items.append([order_id, n, prod, random.choice(sellers)[0],
                          ts(approved + timedelta(days=3)), prices[prod], freight])

        ptype = random.choices(PAYMENT_TYPES, weights=[74, 19, 5, 2])[0]
        installments = random.randint(1, 10) if ptype == "credit_card" else 1
        payments.append([order_id, 1, ptype, installments, round(total, 2)])

        if status == "delivered" and random.random() > 0.05:
            late = delivered and delivered > estimated
            score = random.choices([1, 2, 3, 4, 5],
                                   weights=[40, 15, 15, 15, 15] if late else [5, 3, 9, 20, 63])[0]
            created = (delivered or purchase) + timedelta(days=1)
            reviews.append([uid(), order_id, score, "", "", ts(created),
                            ts(created + timedelta(days=2))])

    # geolocation: a few jittered points per zip prefix (the real file has many per prefix)
    zips = {(s[1], s[3]) for s in sellers} | {(p[1], p[3]) for p in people}
    geo = []
    for zip_prefix, st in sorted(zips):
        lat, lng = STATE_CENTRES[st]
        for _ in range(3):
            geo.append([zip_prefix, round(lat + random.uniform(-0.5, 0.5), 6),
                        round(lng + random.uniform(-0.5, 0.5), 6), CITIES[st], st])
    write(out / "olist_geolocation_dataset.csv",
          ["geolocation_zip_code_prefix", "geolocation_lat", "geolocation_lng",
           "geolocation_city", "geolocation_state"], geo)

    write(out / "olist_customers_dataset.csv",
          ["customer_id", "customer_unique_id", "customer_zip_code_prefix",
           "customer_city", "customer_state"], customers)
    write(out / "olist_orders_dataset.csv",
          ["order_id", "customer_id", "order_status", "order_purchase_timestamp",
           "order_approved_at", "order_delivered_carrier_date",
           "order_delivered_customer_date", "order_estimated_delivery_date"], orders)
    write(out / "olist_order_items_dataset.csv",
          ["order_id", "order_item_id", "product_id", "seller_id", "shipping_limit_date",
           "price", "freight_value"], items)
    write(out / "olist_order_payments_dataset.csv",
          ["order_id", "payment_sequential", "payment_type", "payment_installments",
           "payment_value"], payments)
    write(out / "olist_order_reviews_dataset.csv",
          ["review_id", "order_id", "review_score", "review_comment_title",
           "review_comment_message", "review_creation_date", "review_answer_timestamp"], reviews)

    print(f"Wrote sample data for {args.orders} orders to {out}/")


if __name__ == "__main__":
    main()
