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


def get(path):
    with urllib.request.urlopen(BASE + path, timeout=30) as resp:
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

    def test_dashboard_page(self):
        with urllib.request.urlopen(BASE + "/dashboard", timeout=30) as resp:
            self.assertEqual(resp.status, 200)
            body = resp.read().decode("utf-8")
        self.assertIn("RushOps", body)
        self.assertIn("/api/rushops", body)


if __name__ == "__main__":
    unittest.main(verbosity=2)
