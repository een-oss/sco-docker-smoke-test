"""Independent reference implementation of the RushOps business rules.

Computed straight from the CrunchCo CSVs with the Python standard library, so the
live API (IRIS SQL) can be checked against a second, separate implementation.
"""
import csv
import datetime as dt
import os

HERE = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(HERE, "..", "dataset")
SNAPSHOT = dt.date(2026, 12, 11)
TS = "%Y-%m-%d %H:%M:%S"


def rows(name):
    with open(os.path.join(DATA_DIR, name), newline="", encoding="utf-8-sig") as fh:
        return list(csv.DictReader(fh))


def parse(value):
    value = (value or "").strip()
    if not value:
        return None
    if len(value) == 10:  # date-only rows exist in sales/purchase orders
        value += " 00:00:00"
    return dt.datetime.strptime(value, TS)


def next_lot(item, asof=SNAPSHOT, min_shelf_days=21):
    """Oldest in-stock lot that is still shippable: expires strictly after asof + min_shelf_days."""
    cutoff = asof + dt.timedelta(days=min_shelf_days)
    best = None
    for r in rows("productInventory.csv"):
        if r["ProductId"] != item:
            continue
        qty = float(r["Quantity"] or 0)
        exp = parse(r["ExpirationDate"])
        if qty <= 0 or exp is None or exp.date() <= cutoff:
            continue
        if best is None or exp < best[0]:
            best = (exp, r)
    return best[1] if best else None


def supplier_kpi(asof=SNAPSHOT):
    names = {r["ID"]: r["Name"] for r in rows("suppliers.csv")}
    stats = {}
    for r in rows("supplyShipments.csv"):
        delivered = parse(r["DeliveryDate"])
        if delivered is None or delivered.date() > asof:
            continue
        entry = stats.setdefault(r["SupplierId"], {"delivered": 0, "onTime": 0})
        entry["delivered"] += 1
        requested = parse(r["RequestedDeliveryDate"])
        if requested is not None and delivered <= requested:
            entry["onTime"] += 1
    out = []
    for sid in sorted(stats):
        entry = stats[sid]
        pct = round(100.0 * entry["onTime"] / entry["delivered"], 1) if entry["delivered"] else 0.0
        out.append({
            "supplierId": sid,
            "supplierName": names.get(sid, sid),
            "delivered": entry["delivered"],
            "onTime": entry["onTime"],
            "onTimePct": pct,
        })
    return out


def warehouse_kpi(asof=SNAPSHOT, horizon_days=21):
    cutoff = asof + dt.timedelta(days=horizon_days)
    total_qty = 0.0
    expiring_qty = 0.0
    for r in rows("productInventory.csv"):
        qty = float(r["Quantity"] or 0)
        exp = parse(r["ExpirationDate"])
        if qty <= 0 or exp is None:
            continue
        total_qty += qty
        if exp.date() <= cutoff:
            expiring_qty += qty
    late = 0
    for r in rows("salesOrders.csv"):
        if r["Status"] != "Open":
            continue
        requested = parse(r["RequestedDeliveryDate"])
        if requested is not None and requested.date() < asof:
            late += 1
    names = {r["ID"]: r["Name"] for r in rows("products.csv")}
    revenue = {}
    for r in rows("salesOrderLines.csv"):
        revenue[r["ProductId"]] = revenue.get(r["ProductId"], 0.0) + float(r["Value"] or 0)
    ordered = sorted(revenue.items(), key=lambda kv: -kv[1])
    return {
        "totalQty": round(total_qty, 2),
        "expiringQty": round(expiring_qty, 2),
        "expiringPct": round(100.0 * expiring_qty / total_qty, 1) if total_qty else 0.0,
        "lateSalesOrders": late,
        "revenueByProduct": [
            {"productId": pid, "productName": names.get(pid, pid), "revenue": round(rev, 2)}
            for pid, rev in ordered
        ],
    }


def items():
    return sorted({r["ProductId"] for r in rows("productInventory.csv")})
