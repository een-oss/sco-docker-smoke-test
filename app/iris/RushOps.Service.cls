/// Business logic for RushOps: next-expiring-lot lookup, supplier on-time KPI, warehouse KPIs.
Class RushOps.Service Extends %RegisteredObject
{

/// Returns "YYYY-MM-DD 00:00:00" for the given day plus offset days.
ClassMethod DayBoundary(asof As %String, offsetDays As %Integer) As %String
{
    Set h = $ZDATEH(asof, 3)
    Quit $ZDATE(h + offsetDays, 3) _ " 00:00:00"
}

/// Next expiring shippable lot for an item as of a date.
/// A lot is shippable when it has stock and expires strictly after asof + minShelfDays days.
ClassMethod NextLot(item As %String, asof As %String, minShelfDays As %Integer) As %DynamicObject
{
    Set out = {}
    Set out.item = item
    Set out.asOf = asof
    Set out.minShelfDays = minShelfDays
    Set boundary = ..DayBoundary(asof, minShelfDays + 1)
    Set out.expiryBoundary = boundary
    Set out.lot = ""
    Set stmt = ##class(%SQL.Statement).%New()
    Set sc = stmt.%Prepare("SELECT TOP 1 ID, LocationId, ProductId, Quantity, UoM, ExpirationDate FROM RushOps.ProductInventory WHERE ProductId = ? AND Quantity > 0 AND ExpirationDate >= ? ORDER BY ExpirationDate ASC")
    If $$$ISERR(sc) {
        Set out.error = $system.Status.GetErrorText(sc)
        Quit out
    }
    Set rs = stmt.%Execute(item, boundary)
    If rs.%Next() {
        Set lot = {}
        Set lot.lotId = rs.%Get("ID")
        Set lot.locationId = rs.%Get("LocationId")
        Set lot.productId = rs.%Get("ProductId")
        Set lot.quantity = rs.%Get("Quantity") + 0
        Set lot.uom = rs.%Get("UoM")
        Set lot.expirationDate = rs.%Get("ExpirationDate")
        Set out.lot = lot
    }
    Quit out
}

/// On-time delivery rate per supplier, counting only deliveries that happened by asof.
ClassMethod SupplierKPI(asof As %String) As %DynamicObject
{
    Set out = {}
    Set out.asOf = asof
    Set arr = []
    Set boundary = ..DayBoundary(asof, 1)
    Set out.deliveryCutoff = boundary
    Set stmt = ##class(%SQL.Statement).%New()
    Set sc = stmt.%Prepare("SELECT s.ID AS SupplierId, s.Name AS SupplierName, COUNT(*) AS Delivered, SUM(CASE WHEN sh.DeliveryDate <= sh.RequestedDeliveryDate THEN 1 ELSE 0 END) AS OnTime FROM RushOps.SupplyShipments sh JOIN RushOps.Suppliers s ON s.ID = sh.SupplierId WHERE sh.DeliveryDate IS NOT NULL AND sh.DeliveryDate < ? GROUP BY s.ID, s.Name ORDER BY s.ID")
    If $$$ISERR(sc) {
        Set out.error = $system.Status.GetErrorText(sc)
        Quit out
    }
    Set rs = stmt.%Execute(boundary)
    While rs.%Next() {
        Set row = {}
        Set row.supplierId = rs.%Get("SupplierId")
        Set row.supplierName = rs.%Get("SupplierName")
        Set delivered = rs.%Get("Delivered") + 0
        Set onTime = rs.%Get("OnTime") + 0
        Set row.delivered = delivered
        Set row.onTime = onTime
        Set row.onTimePct = $JUSTIFY(100 * onTime / delivered, 1, 1) + 0
        Do arr.%Push(row)
    }
    Set out.suppliers = arr
    Quit out
}

/// Warehouse-level KPIs: expiring inventory, late sales orders, revenue by product.
ClassMethod WarehouseKPI(asof As %String) As %DynamicObject
{
    Set out = {}
    Set out.asOf = asof
    Set horizonDays = 21
    Set out.horizonDays = horizonDays
    Set expiry = ..DayBoundary(asof, horizonDays + 1)
    Set stmt = ##class(%SQL.Statement).%New()
    Set sc = stmt.%Prepare("SELECT SUM(Quantity) AS TotalQty, SUM(CASE WHEN ExpirationDate < ? THEN Quantity ELSE 0 END) AS ExpiringQty FROM RushOps.ProductInventory WHERE Quantity > 0")
    If $$$ISERR(sc) {
        Set out.error = $system.Status.GetErrorText(sc)
        Quit out
    }
    Set rs = stmt.%Execute(expiry)
    Set inv = {}
    If rs.%Next() {
        Set totalQty = rs.%Get("TotalQty") + 0
        Set expiringQty = rs.%Get("ExpiringQty") + 0
        Set inv.totalQty = totalQty
        Set inv.expiringQty = expiringQty
        Set inv.expiringPct = $SELECT(totalQty > 0: $JUSTIFY(100 * expiringQty / totalQty, 1, 1) + 0, 1: 0)
        Set inv.expiryBoundary = expiry
    }
    Set out.inventory = inv

    Set sc = stmt.%Prepare("SELECT COUNT(*) AS C FROM RushOps.SalesOrders WHERE Status = 'Open' AND RequestedDeliveryDate < ?")
    If $$$ISERR(sc) {
        Set out.error = $system.Status.GetErrorText(sc)
        Quit out
    }
    Set rs = stmt.%Execute(..DayBoundary(asof, 0))
    Set out.lateSalesOrders = 0
    If rs.%Next() Set out.lateSalesOrders = rs.%Get("C") + 0

    Set sc = stmt.%Prepare("SELECT p.ID AS ProductId, p.Name AS ProductName, SUM(sol.Value) AS Revenue FROM RushOps.SalesOrderLines sol JOIN RushOps.Products p ON p.ID = sol.ProductId GROUP BY p.ID, p.Name ORDER BY Revenue DESC")
    If $$$ISERR(sc) {
        Set out.error = $system.Status.GetErrorText(sc)
        Quit out
    }
    Set rs = stmt.%Execute()
    Set rev = []
    While rs.%Next() {
        Set row = {}
        Set row.productId = rs.%Get("ProductId")
        Set row.productName = rs.%Get("ProductName")
        Set row.revenue = rs.%Get("Revenue") + 0
        Do rev.%Push(row)
    }
    Set out.revenueByProduct = rev
    Quit out
}

}
