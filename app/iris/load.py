"""Embedded Python loader: loads the CrunchCo CSVs into the RushOps SQL schema.

Runs inside IRIS via %SYS.Python.Run from RushOps.Setup.LoadData.
Files are read from /external/dataset (bind mount of the repo's dataset/ folder).
"""
import csv
import traceback

import iris

BASE = "/external/dataset"

S, D, N = "s", "d", "n"  # string / timestamp / numeric

SPECS = [
    ("suppliers.csv", "RushOps.Suppliers", [
        ("ID", "ID", S), ("Name", "Name", S), ("Type", "Type", S),
        ("Status", "Status", S), ("PrimaryLocation", "PrimaryLocation", S)]),
    ("customers.csv", "RushOps.Customers", [
        ("ID", "ID", S), ("Name", "Name", S), ("Type", "Type", S),
        ("Status", "Status", S), ("PrimaryLocation", "PrimaryLocation", S)]),
    ("carriers.csv", "RushOps.Carriers", [
        ("ID", "ID", S), ("Name", "Name", S), ("Type", "Type", S), ("Status", "Status", S)]),
    ("locations.csv", "RushOps.Locations", [
        ("ID", "ID", S), ("Name", "Name", S), ("Type", "Type", S), ("Status", "Status", S),
        ("Street", "Street", S), ("City", "City", S), ("State", "State", S),
        ("Country", "Country", S), ("Zip", "Zip", S), ("Coordinates", "Coordinates", S)]),
    ("products.csv", "RushOps.Products", [
        ("ID", "ID", S), ("Name", "Name", S), ("Type", "Type", S), ("Brand", "Brand", S),
        ("Category", "Category", S), ("Family", "Family", S), ("ImageUrl", "ImageUrl", S)]),
    ("productInventory.csv", "RushOps.ProductInventory", [
        ("id", "ID", S), ("LocationId", "LocationId", S), ("ProductId", "ProductId", S),
        ("Quantity", "Quantity", N), ("UoM", "UoM", S), ("ExpirationDate", "ExpirationDate", D)]),
    ("inventoryThresholds.csv", "RushOps.InventoryThresholds", [
        ("id", "ID", S), ("LocationId", "LocationId", S), ("ProductId", "ProductId", S),
        ("UpperThreshold", "UpperThreshold", N), ("LowerThreshold", "LowerThreshold", N)]),
    ("BOM.csv", "RushOps.BOM", [
        ("bomid", "BomId", S), ("ProductId", "ProductId", S), ("ItemId", "ItemId", S),
        ("Parent Item Id", "ParentItemId", S), ("Quantity", "Quantity", N),
        ("Unit of Measure", "UnitOfMeasure", S), ("Is Alternate", "IsAlternate", S),
        ("SubstituteFor", "SubstituteFor", S)]),
    ("demandPlan.csv", "RushOps.DemandPlan", [
        ("ID", "ID", S), ("Product", "Product", S), ("Location", "Location", S),
        ("StartDate", "StartDate", D), ("PeriodLength", "PeriodLength", N),
        ("Quantity", "Quantity", N), ("QuantityUOM", "QuantityUOM", S)]),
    ("purchaseOrders.csv", "RushOps.PurchaseOrders", [
        ("ID", "ID", S), ("SupplierId", "SupplierId", S), ("Status", "Status", S),
        ("PlacedDate", "PlacedDate", D), ("ShipTo", "ShipTo", S), ("OrderValue", "OrderValue", N),
        ("ValueCurrency", "ValueCurrency", S), ("RequestShipDate", "RequestShipDate", D),
        ("RequestedDeliveryDate", "RequestedDeliveryDate", D)]),
    ("purchaseOrderLines.csv", "RushOps.PurchaseOrderLines", [
        ("ID", "ID", S), ("OrderId", "OrderId", S), ("lineNumber", "LineNumber", N),
        ("ProductId", "ProductId", S), ("Quantity", "Quantity", N), ("UoM", "UoM", S),
        ("Status", "Status", S), ("Value", "Value", N), ("Currency", "Currency", S)]),
    ("supplyShipments.csv", "RushOps.SupplyShipments", [
        ("ID", "ID", S), ("SupplierId", "SupplierId", S), ("Status", "Status", S),
        ("CarrierID", "CarrierID", S), ("OriginId", "OriginId", S), ("DestinationId", "DestinationId", S),
        ("ShipDate", "ShipDate", D), ("ETA", "ETA", D), ("DeliveryDate", "DeliveryDate", D),
        ("RequestedDeliveryDate", "RequestedDeliveryDate", D),
        ("CommittedDeliveryDate", "CommittedDeliveryDate", D),
        ("TransportMode", "TransportMode", S), ("LatestCoordinate", "LatestCoordinate", S)]),
    ("supplyShipmentLines.csv", "RushOps.SupplyShipmentLines", [
        ("ID", "ID", S), ("ShipmentId", "ShipmentId", S), ("lineNumber", "LineNumber", N),
        ("OrderLineId", "OrderLineId", S), ("OrderId", "OrderId", S),
        ("OrderLineNumber", "OrderLineNumber", N), ("ProductId", "ProductId", S),
        ("Quantity", "Quantity", N), ("UoM", "UoM", S)]),
    ("salesOrders.csv", "RushOps.SalesOrders", [
        ("ID", "ID", S), ("CustomerId", "CustomerId", S), ("Status", "Status", S),
        ("Type", "Type", S), ("PlacedDate", "PlacedDate", D), ("ShipTo", "ShipTo", S),
        ("OrderValue", "OrderValue", N), ("ValueCurrency", "ValueCurrency", S),
        ("RequestShipDate", "RequestShipDate", D), ("RequestedDeliveryDate", "RequestedDeliveryDate", D),
        ("CommittedShipDate", "CommittedShipDate", D), ("CommittedDeliveryDate", "CommittedDeliveryDate", D)]),
    ("salesOrderLines.csv", "RushOps.SalesOrderLines", [
        ("ID", "ID", S), ("OrderId", "OrderId", S), ("lineNumber", "LineNumber", N),
        ("ProductId", "ProductId", S), ("Quantity", "Quantity", N), ("UoM", "UoM", S),
        ("Status", "Status", S), ("Value", "Value", N), ("Currency", "Currency", S)]),
    ("salesShipments.csv", "RushOps.SalesShipments", [
        ("ID", "ID", S), ("CustomerId", "CustomerId", S), ("Status", "Status", S),
        ("CarrierID", "CarrierID", S), ("OriginId", "OriginId", S), ("DestinationId", "DestinationId", S),
        ("ShipDate", "ShipDate", D), ("ETA", "ETA", D), ("DeliveryDate", "DeliveryDate", D),
        ("RequestedDeliveryDate", "RequestedDeliveryDate", D),
        ("CommittedDeliveryDate", "CommittedDeliveryDate", D),
        ("TransportMode", "TransportMode", S), ("LatestCoordinate", "LatestCoordinate", S)]),
    ("salesShipmentLines.csv", "RushOps.SalesShipmentLines", [
        ("ID", "ID", S), ("ShipmentId", "ShipmentId", S), ("lineNumber", "LineNumber", N),
        ("OrderLineId", "OrderLineId", S), ("OrderId", "OrderId", S),
        ("OrderLineNumber", "OrderLineNumber", N), ("ProductId", "ProductId", S),
        ("Quantity", "Quantity", N), ("UoM", "UoM", S)]),
]


def norm_date(value):
    v = (value or "").strip()
    if not v:
        return None
    return v + " 00:00:00" if len(v) == 10 else v


def norm_num(value):
    v = (value or "").strip()
    if not v:
        return None
    try:
        return float(v)
    except ValueError:
        return None


def norm_str(value):
    v = (value or "").strip()
    return v if v else None


def sql_literal(value):
    """Render a value as a SQL literal. Parameters are avoided because IRIS wraps None
    and mixed Python types inconsistently through iris.sql.exec bindings."""
    if value is None:
        return "NULL"
    if isinstance(value, float):
        return repr(value)
    return "'" + str(value).replace("'", "''") + "'"


def load_one(filename, table, cols):
    with open(BASE + "/" + filename, newline="", encoding="utf-8-sig") as fh:
        rows = list(csv.DictReader(fh))
    names = [c[1] for c in cols]
    prefix = "INSERT INTO %s (%s) VALUES (" % (table, ",".join(names))
    loaded = 0
    for row in rows:
        vals = []
        for header, _col, kind in cols:
            raw = row.get(header)
            vals.append(norm_date(raw) if kind == D else norm_num(raw) if kind == N else norm_str(raw))
        iris.sql.exec(prefix + ",".join(sql_literal(v) for v in vals) + ")")
        loaded += 1
    print("loaded %-32s %6d rows" % (table, loaded))
    return loaded


total = 0
for spec in SPECS:
    total += load_one(*spec)
print("RushOps load complete: %d rows across %d tables" % (total, len(SPECS)))


# ---------------------------------------------------------------------------
# Task 3: humidity readings and issue raising
# ---------------------------------------------------------------------------
"""Humidity ingest (Task 3): warehouse readings and issue raising.

Primary source: Open-Meteo forecast for the CrunchCo warehouse coordinates (no API key).
Fallback: dataset/weather_humidity_sample.json, a recorded feed shipped with the repo, so the
demo runs offline exactly as the contest Q&A suggested for reviewers without network access.
"""
import datetime as dt
import json
import urllib.request


HUM_LOCATION = "LOC-WARE-001"
SNAPSHOT = dt.datetime(2026, 12, 11)   # scenario clock used to align the recorded feed
LAT, LON = 40.264070, -76.795410
THRESHOLD = 70.0   # relative humidity percent that warrants an issue for soft goods
CRITICAL = 80.0
ONLINE_URL = (
    "https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s"
    "&hourly=relative_humidity_2m&forecast_days=3&timezone=America%%2FNew_York"
    % (LAT, LON)
)
FALLBACK = "/external/dataset/weather_humidity_sample.json"


def fetch_online():
    with urllib.request.urlopen(ONLINE_URL, timeout=20) as resp:
        payload = json.loads(resp.read().decode("utf-8"))
    hours = payload["hourly"]
    return (
        [{"time": t, "humidity": v} for t, v in zip(hours["time"], hours["relative_humidity_2m"]) if v is not None],
        "open-meteo",
    )


def fetch_fallback():
    """Recorded feed, re-based onto the scenario clock so it lines up with the snapshot date."""
    with open(FALLBACK, encoding="utf-8") as fh:
        payload = json.load(fh)
    readings = []
    for i, r in enumerate(payload["readings"]):
        when = SNAPSHOT + dt.timedelta(hours=i)
        readings.append({"time": when.strftime("%Y-%m-%d %H:%M:%S"), "humidity": r["humidity"]})
    return readings, "recorded-sample-scenario"


def normalize_time(value):
    value = value.strip().replace("T", " ")
    if len(value) == 10:
        return value + " 00:00:00"
    if len(value) == 16:
        return value + ":00"
    return value


def sql_literal(value):
    if value is None:
        return "NULL"
    if isinstance(value, float):
        return repr(value)
    return "'" + str(value).replace("'", "''") + "'"


def ingest_humidity():
    try:
        readings, source = fetch_online()
    except Exception as exc:  # offline runner or API change: use the recorded feed
        print("open-meteo unavailable (%s); using recorded sample feed" % exc)
        readings, source = fetch_fallback()

    iris.sql.exec("DELETE FROM RushOps.HumidityReadings")
    iris.sql.exec("DELETE FROM RushOps.Issues")
    for r in readings:
        iris.sql.exec(
            "INSERT INTO RushOps.HumidityReadings (LocationId, ReadingTime, HumidityPct, Source) VALUES (%s,%s,%s,%s)"
            % (sql_literal(HUM_LOCATION), sql_literal(normalize_time(r["time"])),
               sql_literal(float(r["humidity"])), sql_literal(source)))

    rows = iris.sql.exec(
        "SELECT ReadingTime, HumidityPct FROM RushOps.HumidityReadings WHERE HumidityPct >= %s ORDER BY ReadingTime"
        % sql_literal(float(THRESHOLD)))
    raised = 0
    for row in rows:
        when = str(row[0])
        pct = float(row[1])
        severity = "Critical" if pct >= CRITICAL else "High"
        iris.sql.exec(
            "INSERT INTO RushOps.Issues (IssueId, LocationId, CreatedAt, Severity, Message, Status) VALUES (%s,%s,%s,%s,%s,%s)"
            % (sql_literal("HUM-%s" % when.replace(" ", "T")), sql_literal(HUM_LOCATION), sql_literal(when),
               sql_literal(severity),
               sql_literal("Humidity %.0f%% forecast at %s. Move cookies and soft goods to the dry aisle and check seals." % (pct, when)),
               sql_literal("Open")))
        raised += 1
    print("humidity ingest: %d readings from %s, %d issues at or above %.0f%%" % (len(readings), source, raised, THRESHOLD))
    return raised



try:
    raised = ingest_humidity()
except Exception:
    print("humidity ingest failed:")
    traceback.print_exc()
    raise
