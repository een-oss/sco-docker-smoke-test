# RushOps - CrunchCo warehouse console

**TL;DR:** RushOps runs on InterSystems Supply Chain Orchestrator Community Edition. It loads the CrunchCo
Holiday Rush dataset into IRIS SQL, serves a REST API that answers "which lot do I pack next?" and computes
supplier on-time KPIs, and ships a one-screen operational overview dashboard for Sam. Everything below is verified
by CI against the real dataset on a live SCO stack.

```
docker compose up -d
docker compose exec sco bash /external/src/install.sh
open http://localhost:52773/api/rushops/dashboard
```

## The problem it solves

Sam manages one warehouse in the middle of the holiday rush. Three things bite him every December:
late supplier deliveries, stock that expires before it ships, and no single screen that shows what to do
first when the shift starts. RushOps turns the snapshot data into those three answers.

## What it does

| Endpoint | What Sam gets |
|---|---|
| `GET /api/rushops/lots/next?item=PART002` | The in-stock lot to pack next: oldest lot that is still shippable, skipping expired lots and lots expiring within 3 weeks. `asof` and `minShelfDays` are query parameters. |
| `GET /api/rushops/kpi/suppliers` | On-time delivery % per supplier, counting only deliveries that happened by the snapshot date. |
| `GET /api/rushops/kpi/warehouse` | Units expiring within 21 days (% and absolute), count of open sales orders past the store's requested date, revenue by product. |
| `GET /api/rushops/humidity` | Peak relative humidity for the warehouse over the next 72 hours, reading count, open issue count, and which source fed it. |
| `GET /api/rushops/issues` | Open humidity issues, one per forecast hour at or above 70% (Critical at 80%). |
| `GET /api/rushops/dashboard` | One self-contained screen: KPI cards (late orders, expiring stock, humidity risk, weakest supplier), supplier table with on-time bars, issue list, lot lookup, revenue table. |

Real answers from the contest dataset (snapshot 2026-12-11):

- Weakest supplier on-time: Prairie Crunch Snacks at 59.3% (156 of 263 deliveries), Golden Oven Bakery at 64.1%.
  Best: Ribbon & Box Packaging at 97.4%.
- For PART002, the oldest lot expires 2026-12-15 - inside the three-week window - so the API correctly returns
  the next lot, expiring 2027-01-02.
- The dashboard shows how much of the on-hand stock expires inside 21 days and how many open store orders
  are already past their requested date.
- Humidity: RushOps pulls a 72-hour hourly relative-humidity forecast for the warehouse coordinates from
  Open-Meteo (free, no API key) and opens an issue for every forecast hour at or above 70%. If the runner has
  no network, it falls back to `dataset/weather_humidity_sample.json`, a recorded feed shipped with the repo,
  so reviewers can always run the demo offline.

## Architecture

```
CrunchCo CSVs (dataset/)  ->  Embedded Python loader  ->  IRIS SQL tables (RushOps schema)
Open-Meteo / recorded feed -> humidity ingest (Embedded Python) -> HumidityReadings + Issues
                                                              |
                              RushOps.Service (SQL + rules) --+--> RushOps.REST (%CSP.REST, /api/rushops)
                                                              |
                                                        dashboard.html (served by the API)
```

- **Data**: all 17 CSV files load into a `RushOps` SQL schema; the loader is Embedded Python running inside IRIS
  (`app/iris/load.py`), so the same engine that serves the API owns the data.
- **Rules**: `RushOps.Service` holds the business logic in SQL (next-expiring lot, on-time KPI, warehouse KPIs).
  The "as of" date is a first-class input everywhere, defaulting to the dataset snapshot date.
- **API**: `RushOps.REST` is a `%CSP.REST` dispatch class registered as the `/api/rushops` web application.
- **Dashboard**: a static HTML page served by the API, reading the live JSON endpoints.

## Quick start (local)

Requirements: Docker with Compose, about 8 GB of free disk for the images.

```bash
git clone https://github.com/een-oss/sco-docker-smoke-test rushops && cd rushops
mkdir -p external && chmod -R 777 external      # IRIS durable data
docker compose up -d                             # SCO CE + web gateway, first pull is ~6 GB
# wait until this returns 200:
curl -s -o /dev/null -w '%{http_code}\n' 'http://localhost:52773/csp/sys/%25CSP.Portal.Home.zen'
docker compose exec sco bash /external/src/install.sh
curl -s 'http://localhost:52773/api/rushops/lots/next?item=PART002'
open http://localhost:52773/api/rushops/dashboard
```

SMP login for the underlying IRIS instance: `superuser` / `SYS`, namespace `SC`.

Demo auth posture: the API answers anonymous requests on purpose. The installer registers `/api/rushops`
with password + unauthenticated auth, enables IRIS's `UnknownUser`, and grants public READ on the SC
database resources, so the dashboard works with no login. This is throwaway-CI posture, not production
practice.

## Tests

```bash
python3 -m unittest discover -s tests -p 'test_reference.py' -v   # rules only, no Docker, <1s
python3 -m unittest tests.test_integration -v                     # against a running stack
```

- `tests/reference.py` is an independent Python implementation of the same rules, computed straight from the CSVs.
- `tests/test_integration.py` calls the live API and compares every answer - all 16 items' next lot, all 6
  suppliers' KPIs, the warehouse KPIs and the dashboard page - with that reference. Two implementations,
  one dataset, no hand-written expected values.
- CI (`.github/workflows/app-ci.yml`) runs the unit job on every push and the full integration job on a
  standard GitHub runner: it starts the SCO stack, installs RushOps, loads the data and runs the live tests.

## Status (honest)

| Area | State |
|---|---|
| Dataset ingest (17 CSVs -> IRIS SQL) | working, CI-verified |
| Next-expiring-lot API | working, CI-verified for all items and a configurable as-of date |
| Supplier on-time KPI | working, CI-verified |
| Warehouse KPIs + dashboard | working, CI-verified |
| Humidity ingest + issue raising (Open-Meteo, offline fallback) | working, CI-verified |
| Native SCO Analytics Cube / Business KPI objects | not yet - KPIs are computed in SQL and issues live in an `Issues` table; moving them into SCO's cube, KPI and Issue Management features is the next step |
| SCO Workbench / Data Integration production | not yet |
| Bonus table | to be filled when the contest's bonus requirements are published |

This is a prototype built ahead of the contest window. It is not an entry until it is submitted and accepted
by the organizers.

## Repository layout

```
app/iris/            ObjectScript classes, Embedded Python loader, dashboard, install script
dataset/             CrunchCo Holiday Rush snapshot (17 CSVs, as of 2026-12-11)
tests/               reference implementation + unit and integration tests
docker-compose.yml   SCO Community Edition + web gateway
.github/workflows/   app-ci.yml (this app), smoke.yml (stack smoke test)
```

## Data

The `dataset/` folder is the public CrunchCo sample data published with the Holiday Rush challenge
(https://github.com/isc-chlangle/sc-developer-contest-setup). It covers 2026-11-20 through 2027-01-31 with a
snapshot date of 2026-12-11; everything after that is open orders and forecast. RushOps treats the snapshot
date as "today" by default and accepts `?asof=YYYY-MM-DD` on every endpoint.
