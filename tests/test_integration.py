"""Integration tests: call the live RushOps API on a running SCO Community Edition stack
and compare every answer with the independent Python reference implementation.

Run against a local stack:
    docker compose up -d
    docker compose exec sco bash /external/src/install.sh
    python3 -m unittest tests.test_integration -v
"""
import datetime as dt
import json
import os
import unittest

import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import urllib.error
import urllib.request

import reference

BASE = os.environ.get("RUSHOPS_BASE", "http://localhost:52773/api/rushops").rstrip("/")
USER = os.environ.get("RUSHOPS_USER", "superuser")
PASSWORD = os.environ.get("RUSHOPS_PASS", "SYS")


def _open(path):
    # The demo app allows unauthenticated access; fall back to basic auth when the
    # stack still demands credentials (401/403), so the tests pass in both postures.
    try:
        return urllib.request.urlopen(urllib.request.Request(BASE + path), timeout=30)
    except urllib.error.HTTPError as exc:
        if exc.code not in (401, 403):
            raise
    import base64
    token = base64.b64encode(("%s:%s" % (USER, PASSWORD)).encode()).decode()
    req = urllib.request.Request(BASE + path)
    req.add_header("Authorization", "Basic " + token)
    return urllib.request.urlopen(req, timeout=30)


def get(path):
    with _open(path) as resp:
        return json.loads(resp.read().decode("utf-8"))


class LiveApiTest(unittest.TestCase):
    def test_home(self):
        home = get("/")
        self.assertEqual(home["service"], "RushOps")
        self.assertIn("/lots/next", " ".join(home["endpoints"]))

    def test_next_lot_matches_reference_for_every_item(self):
        checked = 0
        for item in reference.items():
            expected = reference.next_lot(item)
            got = get("/lots/next?item=" + item)
            self.assertEqual(got["item"], item)
            self.assertEqual(got["asOf"], reference.SNAPSHOT.isoformat())
            if expected is None:
                self.assertIn(got["lot"], ("", None), item)
            else:
                self.assertIsInstance(got["lot"], dict, item)
                self.assertEqual(got["lot"]["lotId"], expected["id"], item)
                self.assertEqual(got["lot"]["productId"], item, item)
                self.assertEqual(got["lot"]["expirationDate"], expected["ExpirationDate"], item)
                self.assertAlmostEqual(got["lot"]["quantity"], float(expected["Quantity"]), places=2)
                checked += 1
        self.assertGreater(checked, 10)

    def test_next_lot_asof_override(self):
        later = "2027-01-20"
        expected = reference.next_lot("PART002", asof=dt.date(2027, 1, 20))
        got = get("/lots/next?item=PART002&asof=" + later)
        self.assertEqual(got["asOf"], later)
        if expected is None:
            self.assertIn(got["lot"], ("", None))
        else:
            self.assertEqual(got["lot"]["lotId"], expected["id"])

    def test_next_lot_missing_item_is_400(self):
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            get("/lots/next")
        self.assertEqual(ctx.exception.code, 400)

    def test_next_lot_unknown_item(self):
        got = get("/lots/next?item=PART-NOPE")
        self.assertIn(got["lot"], ("", None))

    def test_supplier_kpi_matches_reference(self):
        expected = reference.supplier_kpi()
        got = get("/kpi/suppliers")
        self.assertEqual(len(got["suppliers"]), len(expected))
        for want, have in zip(expected, got["suppliers"]):
            self.assertEqual(have["supplierId"], want["supplierId"])
            self.assertEqual(have["supplierName"], want["supplierName"])
            self.assertEqual(have["delivered"], want["delivered"])
            self.assertEqual(have["onTime"], want["onTime"])
            self.assertAlmostEqual(have["onTimePct"], want["onTimePct"], delta=0.11)

    def test_warehouse_kpi_matches_reference(self):
        want = reference.warehouse_kpi()
        got = get("/kpi/warehouse")
        self.assertAlmostEqual(got["inventory"]["totalQty"], want["totalQty"], delta=0.01)
        self.assertAlmostEqual(got["inventory"]["expiringQty"], want["expiringQty"], delta=0.01)
        self.assertAlmostEqual(got["inventory"]["expiringPct"], want["expiringPct"], delta=0.11)
        self.assertEqual(got["lateSalesOrders"], want["lateSalesOrders"])
        self.assertEqual(len(got["revenueByProduct"]), len(want["revenueByProduct"]))
        for have, exp in zip(got["revenueByProduct"], want["revenueByProduct"]):
            self.assertEqual(have["productId"], exp["productId"])
            self.assertAlmostEqual(have["revenue"], exp["revenue"], delta=0.05)

    def test_humidity_and_issues(self):
        summary = get("/humidity")
        self.assertGreater(summary["readings"], 0)
        self.assertTrue(summary["sources"])
        self.assertIn(summary["sources"][0], ("open-meteo", "recorded-sample-scenario"))
        issues = get("/issues")
        self.assertEqual(issues["count"], summary["openIssues"])
        self.assertEqual(len(issues["issues"]), issues["count"])
        for issue in issues["issues"][:3]:
            self.assertIn(issue["severity"], ("High", "Critical"))
            self.assertIn("Humidity", issue["message"])

    def test_recorded_feed_expectation(self):
        """With the recorded sample feed, exactly the readings at or above 70% raise issues."""
        summary = get("/humidity")
        if "recorded-sample-scenario" not in summary["sources"]:
            self.skipTest("live Open-Meteo source in use; sample count does not apply")
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dataset",
                               "weather_humidity_sample.json"), encoding="utf-8") as fh:
            sample = json.load(fh)
        expected = sum(1 for r in sample["readings"] if r["humidity"] >= 70)
        self.assertEqual(summary["openIssues"], expected)

    def test_dashboard_page(self):
        with _open("/dashboard") as resp:
            self.assertEqual(resp.status, 200)
            body = resp.read().decode("utf-8")
        self.assertIn("RushOps", body)
        self.assertIn("/api/rushops", body)


if __name__ == "__main__":
    unittest.main(verbosity=2)
