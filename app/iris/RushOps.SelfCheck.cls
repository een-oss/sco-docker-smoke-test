/// Diagnostic self-check: prints how timestamp values are stored and how the
/// KPI boundary comparisons evaluate on the loaded data. Exists so CI (or a
/// reviewer) can see the real stored values, not assumptions about them.
Class RushOps.SelfCheck Extends %RegisteredObject
{

ClassMethod Run() As %Status
{
    Do ..Q("INVENTORY-TOP5", "SELECT TOP 5 ID, ProductId, Quantity, ExpirationDate, %INTERNAL(ExpirationDate) AS I FROM RushOps.ProductInventory ORDER BY ID")
    Do ..Q("INVENTORY-COUNTS", "SELECT COUNT(*) AS C, SUM(CASE WHEN ExpirationDate < '2027-01-02 00:00:00' THEN 1 ELSE 0 END) AS BEFOREBOUNDARY, SUM(CASE WHEN ExpirationDate >= '2027-01-02 00:00:00' THEN 1 ELSE 0 END) AS ATORAFTER FROM RushOps.ProductInventory")
    Do ..Q("PART002-LOTS", "SELECT ID, Quantity, ExpirationDate, %INTERNAL(ExpirationDate) AS I FROM RushOps.ProductInventory WHERE ProductId = 'PART002' ORDER BY ExpirationDate")
    Do ..Q("SHIPMENT-COMPARE", "SELECT TOP 2 ID, DeliveryDate, %INTERNAL(DeliveryDate) AS I FROM RushOps.SupplyShipments WHERE DeliveryDate IS NOT NULL ORDER BY ID")
    Do ..Params()
    Quit $$$OK
}

ClassMethod Q(label As %String, sql As %String)
{
    Write "== ", label, " ==", !
    Set st = ##class(%SQL.Statement).%New()
    Set sc = st.%Prepare(sql)
    If $$$ISERR(sc) {
        Write "prepare failed: ", $system.Status.GetErrorText(sc), !
        Quit
    }
    Set rs = st.%Execute()
    While rs.%Next() {
        Set line = ""
        For c = 1:1:rs.%ResultColumnCount {
            Set line = line _ $SELECT(c > 1:" | ", 1:"") _ rs.%GetData(c)
        }
        Write line, !
    }
}

/// Same query as RushOps.Service.NextLot: once parameter-bound, once with literals.
ClassMethod Params()
{
    Write "== PARAMS ==", !
    Set st = ##class(%SQL.Statement).%New()
    Set sc = st.%Prepare("SELECT TOP 1 ID, ExpirationDate FROM RushOps.ProductInventory WHERE ProductId = ? AND Quantity > 0 AND ExpirationDate >= ? ORDER BY ExpirationDate")
    If $$$ISERR(sc) {
        Write "prepare failed: ", $system.Status.GetErrorText(sc), !
        Quit
    }
    Set rs = st.%Execute("PART002", "2027-01-02 00:00:00")
    If rs.%Next() {
        Write "param-bound next lot: ", rs.%Get("ID"), " | ", rs.%Get("ExpirationDate"), !
    } Else {
        Write "param-bound next lot: NONE", !
    }
    Set st2 = ##class(%SQL.Statement).%New()
    Set sc = st2.%Prepare("SELECT TOP 1 ID, ExpirationDate FROM RushOps.ProductInventory WHERE ProductId = 'PART002' AND Quantity > 0 AND ExpirationDate >= '2027-01-02 00:00:00' ORDER BY ExpirationDate")
    If $$$ISERR(sc) {
        Write "prepare failed: ", $system.Status.GetErrorText(sc), !
        Quit
    }
    Set rs = st2.%Execute()
    If rs.%Next() {
        Write "literal next lot:    ", rs.%Get("ID"), " | ", rs.%Get("ExpirationDate"), !
    } Else {
        Write "literal next lot:    NONE", !
    }
}

}
