/// Installs the RushOps schema, loads the CrunchCo dataset and registers the REST application.
Class RushOps.Setup Extends %RegisteredObject
{

/// Dataset snapshot date used as "today" when a caller does not pass asof.
Parameter SNAPSHOTDATE = "2026-12-11";

ClassMethod Init() As %Status
{
    Set sc = $$$OK
    Write "== RushOps.Setup.Init ==", !
    Set sc = ..CreateTables()
    If $$$ISERR(sc) {
        Write "FAIL tables: ", $system.Status.GetErrorText(sc), !
        Quit sc
    }
    Write "tables: ok", !
    Set sc = ..LoadData()
    If $$$ISERR(sc) {
        Write "FAIL load: ", $system.Status.GetErrorText(sc), !
        Quit sc
    }
    Write "data: ok", !
    Set sc = ..RegisterApp()
    If $$$ISERR(sc) {
        Write "FAIL app: ", $system.Status.GetErrorText(sc), !
        Quit sc
    }
    Write "rest app: ok", !
    Set sc = ..GrantSqlAccess()
    If $$$ISERR(sc) {
        Write "FAIL grants: ", $system.Status.GetErrorText(sc), !
        Quit sc
    }
    Write "grants: ok", !
    Quit sc
}

/// Grants SELECT on every RushOps table to the RushOpsDemo role. Database-resource
/// access alone is not enough: embedded SQL checks table-level SQL privileges, and
/// anonymous callers only carry RushOpsDemo through the app's MatchRoles.
ClassMethod GrantSqlAccess() As %Status
{
    Set tables = $LISTBUILD("Suppliers", "Customers", "Carriers", "Locations", "Products", "ProductInventory", "InventoryThresholds", "BOM", "DemandPlan", "PurchaseOrders", "PurchaseOrderLines", "SupplyShipments", "SupplyShipmentLines", "SalesOrders", "SalesOrderLines", "SalesShipments", "SalesShipmentLines", "HumidityReadings", "Issues")
    Set sc = $$$OK
    For i = 1:1:$LISTLENGTH(tables) {
        Set sql = "GRANT SELECT ON RushOps." _ $LIST(tables, i) _ " TO RushOpsDemo"
        Set stmt = ##class(%SQL.Statement).%New()
        Set sc = stmt.%Prepare(sql)
        If $$$ISOK(sc) {
            Set rs = stmt.%Execute()
            If rs.%SQLCODE < 0 Set sc = $$$ERROR($$$GeneralError, "grant failed: " _ sql _ " SQLCODE=" _ rs.%SQLCODE _ " " _ rs.%Message)
        }
        If $$$ISERR(sc) {
            Write "  grant failed: ", sql, " -> ", $system.Status.GetErrorText(sc), !
            Quit
        }
    }
    Quit sc
}

ClassMethod CreateTables() As %Status
{
    Set ddl = ..DDL()
    Set stmt = ##class(%SQL.Statement).%New()
    For i = 1:1:$LISTLENGTH(ddl) {
        Set sql = $LIST(ddl, i)
        Set sc = stmt.%Prepare(sql)
        If $$$ISERR(sc) {
            Write "  ddl failed: ", sql, " -> ", $system.Status.GetErrorText(sc), !
            Quit
        }
        Do stmt.%Execute()
    }
    Quit $$$OK
}

ClassMethod DDL() As %List
{
    Set l = ""
    Set l = l_$LISTBUILD("DROP TABLE RushOps.SalesShipmentLines")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.SalesShipments")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.SalesOrderLines")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.SalesOrders")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.SupplyShipmentLines")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.SupplyShipments")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.PurchaseOrderLines")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.PurchaseOrders")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.ProductInventory")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.InventoryThresholds")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.DemandPlan")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.BOM")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.Products")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.Locations")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.Customers")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.Carriers")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.HumidityReadings")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.Issues")
    Set l = l_$LISTBUILD("DROP TABLE RushOps.Suppliers")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.HumidityReadings (LocationId VARCHAR(64), ReadingTime TIMESTAMP, HumidityPct DOUBLE, Source VARCHAR(32) COLLATE %EXACT)")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.Issues (IssueId VARCHAR(80) NOT NULL, LocationId VARCHAR(64), CreatedAt TIMESTAMP, Severity VARCHAR(16) COLLATE %EXACT, Message VARCHAR(400) COLLATE %EXACT, Status VARCHAR(16), PRIMARY KEY (IssueId))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.Suppliers (ID VARCHAR(64) NOT NULL, Name VARCHAR(128) COLLATE %EXACT, Type VARCHAR(64), Status VARCHAR(32), PrimaryLocation VARCHAR(64), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.Customers (ID VARCHAR(64) NOT NULL, Name VARCHAR(128) COLLATE %EXACT, Type VARCHAR(64), Status VARCHAR(32), PrimaryLocation VARCHAR(64), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.Carriers (ID VARCHAR(64) NOT NULL, Name VARCHAR(128) COLLATE %EXACT, Type VARCHAR(64), Status VARCHAR(32), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.Locations (ID VARCHAR(64) NOT NULL, Name VARCHAR(128) COLLATE %EXACT, Type VARCHAR(64), Status VARCHAR(32), Street VARCHAR(128) COLLATE %EXACT, City VARCHAR(64) COLLATE %EXACT, State VARCHAR(32) COLLATE %EXACT, Country VARCHAR(32) COLLATE %EXACT, Zip VARCHAR(16) COLLATE %EXACT, Coordinates VARCHAR(64), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.Products (ID VARCHAR(64) NOT NULL, Name VARCHAR(128) COLLATE %EXACT, Type VARCHAR(64), Brand VARCHAR(64) COLLATE %EXACT, Category VARCHAR(64) COLLATE %EXACT, Family VARCHAR(64) COLLATE %EXACT, ImageUrl VARCHAR(255), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.ProductInventory (ID VARCHAR(80) NOT NULL, LocationId VARCHAR(64), ProductId VARCHAR(64), Quantity DOUBLE, UoM VARCHAR(16) COLLATE %EXACT, ExpirationDate TIMESTAMP, PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE INDEX InvItemExp ON RushOps.ProductInventory (ProductId, ExpirationDate)")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.InventoryThresholds (ID VARCHAR(80) NOT NULL, LocationId VARCHAR(64), ProductId VARCHAR(64), UpperThreshold DOUBLE, LowerThreshold DOUBLE, PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.BOM (BomId VARCHAR(64) NOT NULL, ProductId VARCHAR(64), ItemId VARCHAR(64), ParentItemId VARCHAR(64), Quantity DOUBLE, UnitOfMeasure VARCHAR(16), IsAlternate VARCHAR(8), SubstituteFor VARCHAR(64), PRIMARY KEY (BomId))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.DemandPlan (ID VARCHAR(80) NOT NULL, Product VARCHAR(64), Location VARCHAR(64), StartDate TIMESTAMP, PeriodLength INTEGER, Quantity DOUBLE, QuantityUOM VARCHAR(16), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.PurchaseOrders (ID VARCHAR(80) NOT NULL, SupplierId VARCHAR(64), Status VARCHAR(32), PlacedDate TIMESTAMP, ShipTo VARCHAR(64), OrderValue DOUBLE, ValueCurrency VARCHAR(8), RequestShipDate TIMESTAMP, RequestedDeliveryDate TIMESTAMP, PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.PurchaseOrderLines (ID VARCHAR(96) NOT NULL, OrderId VARCHAR(80), LineNumber INTEGER, ProductId VARCHAR(64), Quantity DOUBLE, UoM VARCHAR(16), Status VARCHAR(32), Value DOUBLE, Currency VARCHAR(8), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.SupplyShipments (ID VARCHAR(80) NOT NULL, SupplierId VARCHAR(64), Status VARCHAR(32), CarrierID VARCHAR(64), OriginId VARCHAR(64), DestinationId VARCHAR(64), ShipDate TIMESTAMP, ETA TIMESTAMP, DeliveryDate TIMESTAMP, RequestedDeliveryDate TIMESTAMP, CommittedDeliveryDate TIMESTAMP, TransportMode VARCHAR(32), LatestCoordinate VARCHAR(64), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE INDEX SupShipSupplier ON RushOps.SupplyShipments (SupplierId)")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.SupplyShipmentLines (ID VARCHAR(96) NOT NULL, ShipmentId VARCHAR(80), LineNumber INTEGER, OrderLineId VARCHAR(96), OrderId VARCHAR(80), OrderLineNumber INTEGER, ProductId VARCHAR(64), Quantity DOUBLE, UoM VARCHAR(16), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.SalesOrders (ID VARCHAR(80) NOT NULL, CustomerId VARCHAR(64), Status VARCHAR(32), Type VARCHAR(32), PlacedDate TIMESTAMP, ShipTo VARCHAR(64), OrderValue DOUBLE, ValueCurrency VARCHAR(8), RequestShipDate TIMESTAMP, RequestedDeliveryDate TIMESTAMP, CommittedShipDate TIMESTAMP, CommittedDeliveryDate TIMESTAMP, PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.SalesOrderLines (ID VARCHAR(96) NOT NULL, OrderId VARCHAR(80), LineNumber INTEGER, ProductId VARCHAR(64), Quantity DOUBLE, UoM VARCHAR(16), Status VARCHAR(32), Value DOUBLE, Currency VARCHAR(8), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.SalesShipments (ID VARCHAR(80) NOT NULL, CustomerId VARCHAR(64), Status VARCHAR(32), CarrierID VARCHAR(64), OriginId VARCHAR(64), DestinationId VARCHAR(64), ShipDate TIMESTAMP, ETA TIMESTAMP, DeliveryDate TIMESTAMP, RequestedDeliveryDate TIMESTAMP, CommittedDeliveryDate TIMESTAMP, TransportMode VARCHAR(32), LatestCoordinate VARCHAR(64), PRIMARY KEY (ID))")
    Set l = l_$LISTBUILD("CREATE TABLE RushOps.SalesShipmentLines (ID VARCHAR(96) NOT NULL, ShipmentId VARCHAR(80), LineNumber INTEGER, OrderLineId VARCHAR(96), OrderId VARCHAR(80), OrderLineNumber INTEGER, ProductId VARCHAR(64), Quantity DOUBLE, UoM VARCHAR(16), PRIMARY KEY (ID))")
    Quit l
}

/// Runs the Embedded Python loader (app/iris/load.py, mounted at /external/src/load.py).
ClassMethod LoadData() As %Status
{
    Quit ..RunPythonScript("/external/src/load.py", "load")
}

/// Runs an Embedded Python script: tries %SYS.Python.Run on the source, then falls back to
/// importing the script as a module after adding its folder to sys.path.
ClassMethod RunPythonScript(path As %String, moduleName As %String) As %Status
{
    Set status = $$$OK
    Write "  python: ", ##class(%SYS.Python).GetPythonVersion(), !
    Set stream = ##class(%Stream.FileCharacter).%New()
    Set sc = stream.LinkToFile(path)
    If $$$ISERR(sc) Quit sc
    Set code = stream.Read(2000000)
    Write "  python: script ", path, " (", $LENGTH(code), " chars)", !
    Try {
        Set sys = ##class(%SYS.Python).Import("sys")
        Do sys.path.insert(0, "/external/src")
        Set mod = ##class(%SYS.Python).Import(moduleName)
        If mod = 0 {
            Set status = $$$ERROR($$$GeneralError, "python import returned 0 for "_moduleName)
        } Else {
            Write "  python: imported module ", moduleName, !
        }
    } Catch ex2 {
        Set status = $$$ERROR($$$GeneralError, "python import failed: "_ex2.DisplayString())
    }
    Quit status
}

/// Registers /api/rushops in the SC namespace with password + unauthenticated access.
ClassMethod RegisterApp() As %Status
{
    Set oldNS = $NAMESPACE
    Set sc = $$$OK
    Set $NAMESPACE = "%SYS"
    Try {
        Set props("NameSpace") = "SC"
        Set props("DispatchClass") = "RushOps.REST"
        Set props("AutheEnabled") = 96
        Set props("Enabled") = 1
        Set props("Description") = "RushOps holiday rush API"
        Set sc = ##class(Security.Applications).Create("/api/rushops", .props)
        If $$$ISERR(sc) {
            Write "  create said: ", $system.Status.GetErrorText(sc), !
            Set sc = ##class(Security.Applications).Modify("/api/rushops", .props)
        }
        If $$$ISOK(sc) {
            Set sc = ..EnableDemoAccess()
        }
    } Catch ex {
        Set sc = $$$ERROR($$$GeneralError, "web app registration failed: "_ex.DisplayString())
    }
    Set $NAMESPACE = oldNS
    Quit sc
}

/// Demo posture for the throwaway CI container: anonymous requests run as UnknownUser,
/// which must be enabled and hold database privileges, otherwise every endpoint
/// answers 403. The RushOpsDemo role carries RW on the SC database resources and is
/// granted to every caller of /api/rushops through the application's MatchRoles.
/// Never do this against real data.
ClassMethod EnableDemoAccess() As %Status
{
    Set oldNS = $NAMESPACE
    Set $NAMESPACE = "%SYS"
    Set sc = $$$OK
    Try {
        If ##class(Security.Users).Exists("UnknownUser") {
            Set uprops("Enabled") = 1
            Set sc = ##class(Security.Users).Modify("UnknownUser", .uprops)
            If $$$ISERR(sc) Throw ##class(%Exception.StatusException).CreateFromStatus(sc)
            Write "  unknownuser: enabled", !
        } Else {
            Write "  unknownuser: account not found", !
        }
        Set sc = ##class(Config.Namespaces).Get("SC", .nsprops)
        If $$$ISERR(sc) Throw ##class(%Exception.StatusException).CreateFromStatus(sc)
        Write "  namespace SC globals db: ", $GET(nsprops("Globals")), ", routines db: ", $GET(nsprops("Routines")), !
        Kill dbs
        If $GET(nsprops("Globals")) '= "" Set dbs(nsprops("Globals")) = 1
        If $GET(nsprops("Routines")) '= "" Set dbs(nsprops("Routines")) = 1
        If '$DATA(dbs) {
            Write "  namespace db lookup empty; falling back to SC", !
            Set dbs("SC") = 1
        }
        Set resources = ""
        Set db = ""
        For {
            Set db = $ORDER(dbs(db))
            Quit:db=""
            Set resName = "%DB_" _ $ZCONVERT(db, "U")
            If ##class(Security.Resources).Exists(resName) {
                Set resources = resources _ $SELECT(resources="":"", 1:",") _ resName _ ":RW"
            } Else {
                Write "  resource ", resName, ": not found", !
            }
        }
        If resources = "" Throw ##class(%Exception.General).%New("no database resources found", "SC")
        If ##class(Security.Roles).Exists("RushOpsDemo") {
            Kill rl
            Set rl("Resources") = resources
            Set sc = ##class(Security.Roles).Modify("RushOpsDemo", .rl)
        } Else {
            Set sc = ##class(Security.Roles).Create("RushOpsDemo", "RushOps demo anonymous access", resources)
        }
        If $$$ISERR(sc) Throw ##class(%Exception.StatusException).CreateFromStatus(sc)
        Write "  role RushOpsDemo: ", resources, !
        Kill app
        Set app("MatchRoles") = ":RushOpsDemo"
        Set sc = ##class(Security.Applications).Modify("/api/rushops", .app)
        If $$$ISERR(sc) Throw ##class(%Exception.StatusException).CreateFromStatus(sc)
        Write "  matchroles: :RushOpsDemo on /api/rushops", !
    } Catch ex {
        Set sc = $$$ERROR($$$GeneralError, "demo access setup failed: "_ex.DisplayString())
    }
    Set $NAMESPACE = oldNS
    Quit sc
}

}
