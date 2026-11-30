"""Embedded Python: ingest warehouse humidity readings and raise issues (Task 3).

Primary source: Open-Meteo forecast for the CrunchCo warehouse coordinates (no API key).
Fallback: dataset/weather_humidity_sample.json, a recorded feed shipped with the repo, so the
demo runs offline exactly as the contest Q&A suggested for reviewers without network access.
"""
import datetime as dt
import json
import urllib.request

import iris

LOCATION = "LOC-WARE-001"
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


def ingest():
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
            % (sql_literal(LOCATION), sql_literal(normalize_time(r["time"])),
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
            % (sql_literal("HUM-%s" % when.replace(" ", "T")), sql_literal(LOCATION), sql_literal(when),
               sql_literal(severity),
               sql_literal("Humidity %.0f%% forecast at %s. Move cookies and soft goods to the dry aisle and check seals." % (pct, when)),
               sql_literal("Open")))
        raised += 1
    print("humidity ingest: %d readings from %s, %d issues at or above %.0f%%" % (len(readings), source, raised, THRESHOLD))
    return raised


# Run the ingest when executed via %SYS.Python.Run
raise_issues = ingest()
