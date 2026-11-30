"""Embedded Python loader: loads the CrunchCo CSVs into the RushOps SQL schema.

Runs inside IRIS via %SYS.Python.Run from RushOps.Setup.LoadData.
Files are read from /external/dataset (bind mount of the repo's dataset/ folder).
"""
import csv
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
