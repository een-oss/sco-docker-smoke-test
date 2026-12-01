/// Diagnostic self-check: prints how timestamp values are stored and how the
/// KPI boundary comparisons evaluate on the loaded data. Exists so CI (or a
/// reviewer) can see the real stored values, not assumptions about them.
Class RushOps.SelfCheck Extends %RegisteredObject
{

ClassMethod Run() As %Status
{
    Do ..EncodingProbe()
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

/// Finds which literal form stores a real timestamp: the bridge mangled bare
/// 'YYYY-MM-DD HH:MM:SS' string literals into giant integers, so try every encoding.
ClassMethod EncodingProbe()
{
    Write "== ENCODING-PROBE ==", !
    Set st = ##class(%SQL.Statement).%New()
    Do st.%Prepare("DROP TABLE RushOps.EncProbe")
    Do st.%Execute()
    Set sc = st.%Prepare("CREATE TABLE RushOps.EncProbe (ID VARCHAR(16) NOT NULL, TS TIMESTAMP, PRIMARY KEY (ID))")
    If $$$ISERR(sc) { Write "probe ddl: ", $system.Status.GetErrorText(sc), ! Quit }
    Do st.%Execute()
    Set ins(1) = "INSERT INTO RushOps.EncProbe (ID,TS) VALUES ('bare','2027-01-02 16:48:00')"
    Set ins(2) = "INSERT INTO RushOps.EncProbe (ID,TS) VALUES ('escape',{ts '2027-01-02 16:48:00'})"
    Set ins(3) = "INSERT INTO RushOps.EncProbe (ID,TS) VALUES ('cast',CAST('2027-01-02 16:48:00' AS TIMESTAMP))"
    Set ins(4) = "INSERT INTO RushOps.EncProbe (ID,TS) VALUES ('tots',TO_TIMESTAMP('2027-01-02 16:48:00'))"
    For i = 1:1:4 {
        Set sc = st.%Prepare(ins(i))
        If $$$ISOK(sc) { Set rs = st.%Execute() If rs.%SQLCODE < 0 Write "insert ", i, " SQLCODE=", rs.%SQLCODE, " ", rs.%Message, ! }
        If $$$ISERR(sc) { Write "insert ", i, " prepare: ", $system.Status.GetErrorText(sc), ! }
    }
    Set sc = st.%Prepare("INSERT INTO RushOps.EncProbe (ID,TS) VALUES ('param',?)")
    If $$$ISOK(sc) { Set rs = st.%Execute("2027-01-02 16:48:00") If rs.%SQLCODE < 0 Write "insert param SQLCODE=", rs.%SQLCODE, " ", rs.%Message, ! }
    Do ..Q("ENCODING-RESULT", "SELECT ID, TS, %INTERNAL(TS) AS I FROM RushOps.EncProbe ORDER BY ID")
    // Comparison forms against the 4 identical probe rows (true value 2027-01-02 16:48:00):
    // each must return 4 for the low boundary and 0 for the high boundary.
    Do ..Cmp("literal", "'2027-01-02 00:00:00'", "'2027-01-03 00:00:00'")
    Do ..Cmp("escape", "{ts '2027-01-02 00:00:00'}", "{ts '2027-01-03 00:00:00'}")
    Do ..Cmp("cast", "CAST('2027-01-02 00:00:00' AS TIMESTAMP)", "CAST('2027-01-03 00:00:00' AS TIMESTAMP)")
    Do ..Cmp("toposix", "TO_POSIXTIME('2027-01-02 00:00:00')", "TO_POSIXTIME('2027-01-03 00:00:00')")
    Do ..Cmp("rawnum", "1154720353406846976", "1154720439006846976")
    Do ..Cmp("external", "'2027-01-02 00:00:00'", "'2027-01-03 00:00:00'", 1)
    // Does DATETIME map to a different (classic $H) storage type in this build?
    Do st.%Prepare("DROP TABLE RushOps.EncProbe2")
    Do st.%Execute()
    Set sc = st.%Prepare("CREATE TABLE RushOps.EncProbe2 (ID VARCHAR(8) NOT NULL, TS DATETIME, PRIMARY KEY (ID))")
    If $$$ISOK(sc) {
        Do st.%Execute()
        Set sc = st.%Prepare("INSERT INTO RushOps.EncProbe2 (ID,TS) VALUES ('bare','2027-01-02 16:48:00')")
        If $$$ISOK(sc) { Set rs = st.%Execute() If rs.%SQLCODE < 0 Write "probe2 insert SQLCODE=", rs.%SQLCODE, " ", rs.%Message, ! }
        Do ..Q("DATETIME-RESULT", "SELECT ID, TS, %INTERNAL(TS) AS I FROM RushOps.EncProbe2")
        Do ..Q("DATETIME-CMP", "SELECT COUNT(*) AS C FROM RushOps.EncProbe2 WHERE TS >= '2027-01-02 00:00:00'")
    } Else {
        Write "probe2 ddl: ", $system.Status.GetErrorText(sc), !
    }
    // Output formatting: ODBC select mode should render the stored value as ISO text.
    Set st3 = ##class(%SQL.Statement).%New()
    Set st3.%SelectMode = 1
    Do st3.%Prepare("SELECT ID, TS FROM RushOps.EncProbe WHERE ID = 'bare'")
    Set rs3 = st3.%Execute()
    If rs3.%Next() Write "odbc-mode read: ", rs3.%Get("TS"), !
}

/// Runs COUNT(*) with TS >= low and TS >= high in the given comparison form and prints both.
/// When external=1 the comparison is done on %EXTERNAL(TS) (display-domain string compare).
ClassMethod Cmp(label As %String, low As %String, high As %String, external As %Boolean = 0)
{
    Set field = $SELECT(external:"%EXTERNAL(TS)", 1:"TS")
    Set st = ##class(%SQL.Statement).%New()
    Set sc = st.%Prepare("SELECT SUM(CASE WHEN " _ field _ " >= " _ low _ " THEN 1 ELSE 0 END) AS LOWC, SUM(CASE WHEN " _ field _ " >= " _ high _ " THEN 1 ELSE 0 END) AS HIGHC FROM RushOps.EncProbe")
    If $$$ISERR(sc) { Write "cmp ", label, ": prepare: ", $system.Status.GetErrorText(sc), ! Quit }
    Set rs = st.%Execute()
    If rs.%Next() Write "cmp ", label, ": >=low=", rs.%Get("LOWC"), " >=high=", rs.%Get("HIGHC"), " (want 4 / 0)", !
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
