/// Concise post-install self-check: prints the invariants the integration tests
/// also assert, so a reviewer sees the real stored values without running Python.
/// Expected values below come from the independent reference (tests/reference.py).
Class RushOps.SelfCheck Extends %RegisteredObject
{

ClassMethod Run() As %Status
{
    // 120 inventory rows; PART002's next shippable lot is 1c9129bd-... expiring 2027-01-02 16:48:00
    Do ..Q("PART002-NEXT-LOT", "SELECT TOP 1 ID, Quantity, ExpirationDate FROM RushOps.ProductInventory WHERE ProductId = 'PART002' AND Quantity > 0 AND ExpirationDate >= '2027-01-02 00:00:00' ORDER BY ExpirationDate")
    // Expiring within 21 days of the 2026-12-11 snapshot: 69660 of 122783 in-stock units (56.7%)
    Do ..Q("EXPIRING-21D", "SELECT SUM(Quantity) AS TOTALQTY, SUM(CASE WHEN ExpirationDate < '2027-01-02 00:00:00' THEN Quantity ELSE 0 END) AS EXPIRINGQTY FROM RushOps.ProductInventory WHERE Quantity > 0")
    // Display fields keep their original case (EXACT collation)
    Do ..Q("SUPPLIER-CASE", "SELECT ID, Name FROM RushOps.Suppliers ORDER BY ID")
    // Weather feed used for this install and its window
    Do ..Q("HUMIDITY-SOURCES", "SELECT Source, COUNT(*) AS C, MIN(ReadingTime) AS FIRSTAT, MAX(ReadingTime) AS LASTAT FROM RushOps.HumidityReadings GROUP BY Source")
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

}
