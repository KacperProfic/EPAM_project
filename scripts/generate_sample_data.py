"""Generate small synthetic source files (the original dataset is not in the repository)."""
import argparse
import csv
import random
from datetime import datetime, timedelta
from pathlib import Path

PRODUCTS = [
    ("Gasoline 95", "Gasoline", "Fuel, Lubricants", 5.5),
    ("Diesel", "Diesel", "Fuel, Lubricants", 5.0),
    ("Engine oil 1L", "Oil", "Fuel, Lubricants", 30.0),
    ("Water 0.5L", "Water", "Non-Alcoholic Beverages", 2.0),
    ("Chocolate bar", "Snacks", "Candy, Snacks", 3.5),
]
STATIONS = [("S1", "SP", "Sao Paulo", "true"), ("S2", "RJ", "Rio de Janeiro", "true"),
            ("S3", "SP", "Campinas", "false"), ("S4", "PR", "Londrina", "false")]
PAYMENTS = ["Cash", "Credit Card", "Debit Card"]


def decimal_comma(value):
    """The source system exports decimals with a comma."""
    return f"{value:.2f}".replace(".", ",")


def write_file(path, rows, first_id, with_employee, rng):
    header = ["sale_id", "station_code", "state", "city", "capital", "order_id"]
    if with_employee:
        header += ["employee_doc_id", "employee"]
    header += ["product", "subcategory", "category", "client_doc_id", "client", "sale_date_time",
               "product_cost", "discount_amount", "amount", "total", "form_of_payment"]
    with open(path, "w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        writer.writerow(header)
        for i in range(rows):
            product, subcategory, category, price = rng.choice(PRODUCTS)
            amount = rng.randint(1, 40)
            discount = rng.choice([0, 0, 0, 1])
            client = rng.randint(1, 50)
            employee = rng.randint(1, 8)
            sold_at = datetime(2019, 1, 1) + timedelta(minutes=rng.randrange(365 * 24 * 60))
            row = [first_id + i, *rng.choice(STATIONS), first_id + i]
            if with_employee:
                row += [f"EMP{employee}", f"Employee {employee}"]
            row += [product, subcategory, category, f"DOC{client}", f"Client {client}",
                    sold_at.strftime("%Y-%m-%d %H:%M:%S"), decimal_comma(price), decimal_comma(discount),
                    amount, decimal_comma(price * amount - discount), rng.choice(PAYMENTS)]
            writer.writerow(row)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rows", type=int, default=5000, help="rows per source file")
    parser.add_argument("--output", type=Path, default=Path("data"))
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    rng = random.Random(42)
    # Ids overlap on purpose: both systems number their sales independently.
    write_file(args.output / "src_self_service_sales.csv", args.rows, 1, False, rng)
    write_file(args.output / "src_standard_sales.csv", args.rows, 1, True, rng)


if __name__ == "__main__":
    main()
