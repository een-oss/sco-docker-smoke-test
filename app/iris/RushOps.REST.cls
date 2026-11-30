/// REST API for RushOps, mounted at /api/rushops.
Class RushOps.REST Extends %CSP.REST
{

Parameter HandleCorsRequest = 1;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
<Route Url="/" Method="GET" Call="Home"/>
<Route Url="/lots/next" Method="GET" Call="NextLot"/>
<Route Url="/kpi/suppliers" Method="GET" Call="SupplierKPI"/>
<Route Url="/kpi/warehouse" Method="GET" Call="WarehouseKPI"/>
<Route Url="/humidity" Method="GET" Call="Humidity"/>
<Route Url="/issues" Method="GET" Call="Issues"/>
<Route Url="/dashboard" Method="GET" Call="Dashboard"/>
</Routes>
}

ClassMethod WriteJSON(obj As %DynamicObject) As %Status
{
    Set %response.ContentType = "application/json"
    Write obj.%ToJSON()
    Quit $$$OK
}

ClassMethod Fail(code As %Integer, message As %String) As %Status
{
    Set %response.Status = code
    Set obj = {}
    Set obj.error = message
    Do ..WriteJSON(obj)
    Quit $$$OK
}

ClassMethod AsOf() As %String
{
    Set asof = $ZSTRIP($GET(%request.Data("asof", 1)), "<>W")
    If asof = "" Set asof = ##class(RushOps.Setup).%GetParameter("SNAPSHOTDATE")
    Quit asof
}

ClassMethod Home() As %Status
{
    Set obj = {}
    Set obj.service = "RushOps"
    Set obj.snapshotDate = ##class(RushOps.Setup).%GetParameter("SNAPSHOTDATE")
    Set obj.endpoints = ["/lots/next?item=PART002&asof=2026-12-11&minShelfDays=21", "/kpi/suppliers?asof=2026-12-11", "/kpi/warehouse?asof=2026-12-11", "/humidity", "/issues", "/dashboard"]
    Quit ..WriteJSON(obj)
}

ClassMethod NextLot() As %Status
{
    Try {
        Set item = $ZCONVERT($ZSTRIP($GET(%request.Data("item", 1)), "<>W"), "U")
        If item = "" Quit ..Fail(400, "query parameter item is required")
        Set asof = ..AsOf()
        Set shelf = $GET(%request.Data("minShelfDays", 1))
        Set shelf = $SELECT($ZSTRIP(shelf, "<>W") = "": 21, 1: $ZSTRIP(shelf, "<>W") + 0)
        Set obj = ##class(RushOps.Service).NextLot(item, asof, shelf)
        Quit ..WriteJSON(obj)
    } Catch ex {
        Quit ..Fail(500, ex.DisplayString())
    }
}

ClassMethod SupplierKPI() As %Status
{
    Try {
        Set obj = ##class(RushOps.Service).SupplierKPI(..AsOf())
        Quit ..WriteJSON(obj)
    } Catch ex {
        Quit ..Fail(500, ex.DisplayString())
    }
}

ClassMethod WarehouseKPI() As %Status
{
    Try {
        Set obj = ##class(RushOps.Service).WarehouseKPI(..AsOf())
        Quit ..WriteJSON(obj)
    } Catch ex {
        Quit ..Fail(500, ex.DisplayString())
    }
}

ClassMethod Humidity() As %Status
{
    Try {
        Set obj = ##class(RushOps.Service).Humidity()
        Quit ..WriteJSON(obj)
    } Catch ex {
        Quit ..Fail(500, ex.DisplayString())
    }
}

ClassMethod Issues() As %Status
{
    Try {
        Set obj = ##class(RushOps.Service).Issues()
        Quit ..WriteJSON(obj)
    } Catch ex {
        Quit ..Fail(500, ex.DisplayString())
    }
}

ClassMethod Dashboard() As %Status
{
    Try {
        Set stream = ##class(%Stream.FileCharacter).%New()
        Set sc = stream.LinkToFile("/external/src/dashboard.html")
        If $$$ISERR(sc) Quit ..Fail(500, "dashboard.html not found")
        Set %response.ContentType = "text/html"
        Write stream.Read(2000000)
        Quit $$$OK
    } Catch ex {
        Quit ..Fail(500, ex.DisplayString())
    }
}

}
