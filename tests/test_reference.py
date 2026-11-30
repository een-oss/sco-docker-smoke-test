"""Unit tests for the pure-Python reference rules. No IRIS, no Docker needed."""
import datetime as dt
import unittest

import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import reference

SNAPSHOT = reference.SNAPSHOT


class ReferenceRulesTest(unittest.TestCase):
    def test_dataset_present(self):
        self.assertEqual(len(reference.rows("productInventory.csv")), 120)
        self.assertEqual(len(reference.rows("suppliers.csv")), 6)

    def test_every_item_has_a_lot_or_is_explained(self):
        for item in reference.items():
            lot = reference.next_lot(item)
            if lot is not None:
                exp = reference.parse(lot["ExpirationDate"])
                self.assertGreater(exp.date(), SNAPSHOT + dt.timedelta(days=21), item)
                self.assertGreater(float(lot["Quantity"]), 0, item)

    def test_expired_and_soon_lots_are_skipped(self):
        # PART002's oldest lot expires 2026-12-15, inside the 3-week window: it must be skipped.
        lot = reference.next_lot("PART002")
        self.assertIsNotNone(lot)
        self.assertGreater(reference.parse(lot["ExpirationDate"]).date(), SNAPSHOT + dt.timedelta(days=21))
        # PART004 has a lot that expired 2026-11-30, before the snapshot.
        lot4 = reference.next_lot("PART004")
        self.assertGreater(reference.parse(lot4["ExpirationDate"]).date(), SNAPSHOT + dt.timedelta(days=21))

    def test_unknown_item_has_no_lot(self):
        self.assertIsNone(reference.next_lot("PART-NOPE"))

    def test_asof_is_configurable(self):
        later = dt.date(2027, 1, 20)
        lot = reference.next_lot("PART002", asof=later)
        if lot is not None:
            self.assertGreater(reference.parse(lot["ExpirationDate"]).date(), later + dt.timedelta(days=21))

    def test_supplier_kpi_sane(self):
        kpi = reference.supplier_kpi()
        self.assertEqual([s["supplierId"] for s in kpi], ["SUP-0001", "SUP-0002", "SUP-0003", "SUP-0004", "SUP-0005", "SUP-0006"])
        for s in kpi:
            self.assertGreater(s["delivered"], 0)
            self.assertLessEqual(s["onTime"], s["delivered"])
            self.assertGreaterEqual(s["onTimePct"], 0)
            self.assertLessEqual(s["onTimePct"], 100)

    def test_warehouse_kpi_sane(self):
        w = reference.warehouse_kpi()
        self.assertGreater(w["totalQty"], 0)
        self.assertGreaterEqual(w["expiringQty"], 0)
        self.assertLessEqual(w["expiringQty"], w["totalQty"])
        self.assertGreaterEqual(w["lateSalesOrders"], 0)
        revenues = [r["revenue"] for r in w["revenueByProduct"]]
        self.assertEqual(revenues, sorted(revenues, reverse=True))


if __name__ == "__main__":
    unittest.main(verbosity=2)
