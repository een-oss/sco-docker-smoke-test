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
    Set sc = $$$OK
    Try {
        Set obj = {}
        Set obj.service = "RushOps"
        Set obj.snapshotDate = ##class(RushOps.Setup).%GetParameter("SNAPSHOTDATE")
        Set obj.endpoints = ["/lots/next?item=PART002&asof=2026-12-11&minShelfDays=21", "/kpi/suppliers?asof=2026-12-11", "/kpi/warehouse?asof=2026-12-11", "/humidity", "/issues", "/dashboard"]
        Set sc = ..WriteJSON(obj)
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

ClassMethod NextLot() As %Status
{
    Set sc = $$$OK
    Try {
        Set item = $ZCONVERT($ZSTRIP($GET(%request.Data("item", 1)), "<>W"), "U")
        Set shelfRaw = $ZSTRIP($GET(%request.Data("minShelfDays", 1)), "<>W")
        If item = "" {
            Set sc = ..Fail(400, "query parameter item is required")
        } Else {
            Set shelf = $SELECT(shelfRaw = "": 21, 1: shelfRaw + 0)
            Set obj = ##class(RushOps.Service).NextLot(item, ..AsOf(), shelf)
            Set sc = ..WriteJSON(obj)
        }
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

ClassMethod SupplierKPI() As %Status
{
    Set sc = $$$OK
    Try {
        Set obj = ##class(RushOps.Service).SupplierKPI(..AsOf())
        Set sc = ..WriteJSON(obj)
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

ClassMethod WarehouseKPI() As %Status
{
    Set sc = $$$OK
    Try {
        Set obj = ##class(RushOps.Service).WarehouseKPI(..AsOf())
        Set sc = ..WriteJSON(obj)
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

ClassMethod Humidity() As %Status
{
    Set sc = $$$OK
    Try {
        Set obj = ##class(RushOps.Service).Humidity()
        Set sc = ..WriteJSON(obj)
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

ClassMethod Issues() As %Status
{
    Set sc = $$$OK
    Try {
        Set obj = ##class(RushOps.Service).Issues()
        Set sc = ..WriteJSON(obj)
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

ClassMethod Dashboard() As %Status
{
    Set sc = $$$OK
    Try {
        Set stream = ##class(%Stream.FileCharacter).%New()
        Set fsc = stream.LinkToFile("/external/src/dashboard.html")
        If $$$ISERR(fsc) {
            Set sc = ..Fail(500, "dashboard.html not found")
        } Else {
            Set %response.ContentType = "text/html"
            Write stream.Read(2000000)
            Set sc = $$$OK
        }
    } Catch ex {
        Set sc = ..Fail(500, ex.DisplayString())
    }
    Quit sc
}

}
