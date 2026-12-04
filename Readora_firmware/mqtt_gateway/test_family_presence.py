import tempfile
import unittest
from datetime import date, datetime, timezone
from pathlib import Path

from family_presence import FamilyPresence


class FamilyPresenceTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.db = Path(self.directory.name) / "presence.sqlite3"
        self.now = int(datetime(2026, 12, 4, 16, 59, tzinfo=timezone.utc).timestamp())
        self.store = FamilyPresence(self.db, lambda: self.now)
        self.addCleanup(self.store._db.close)
        self.assertTrue(self.store.assign("original", "child", "board", "first-claim"))

    def record(self, seconds, present):
        self.now += seconds
        self.store.sample("board", present, self.now, self.now)

    def report(self, day, period="day", assignment="original", user="child", claim="first-claim"):
        return self.store.report(assignment, user, "board", claim,
                                 date.fromisoformat(day), period, "Asia/Ho_Chi_Minh")

    def test_cross_midnight_splits_seconds_and_counts_visit_once(self):
        self.record(30, True)
        self.record(60, False)
        first = self.report("2026-12-04")
        second = self.report("2026-12-05")
        self.assertEqual((first["seconds"], first["visitCount"]), (30, 1))
        self.assertEqual((second["seconds"], second["visitCount"]), (30, 0))
        self.assertEqual(self.report("2026-12-05", "month")["seconds"], 60)
        self.assertEqual(self.report("2026-12-05", "quarter")["visitCount"], 1)

    def test_gap_closes_at_last_heartbeat_and_duplicate_does_not_extend_visit(self):
        self.record(10, True)
        self.record(20, True)
        self.store.sample("board", False, self.now, self.now)
        self.now += 100
        report = self.report("2026-12-04")
        self.assertEqual(report["seconds"], 20)
        self.assertFalse(report["current"])
        self.assertTrue(report["days"][0]["missing"])
        self.record(10, True)
        self.record(20, False)
        self.assertEqual(self.report("2026-12-05")["seconds"], 20)

    def test_persists_and_isolates_ownership_on_reassignment(self):
        self.record(10, True)
        self.record(20, False)
        previous = self.store
        self.store = FamilyPresence(self.db, lambda: self.now)
        self.addCleanup(self.store._db.close)
        self.assertEqual(self.report("2026-12-04")["seconds"], 20)
        self.assertFalse(self.store.assign("original", "other", "board", "first-claim"))
        self.assertFalse(self.store.assign("original", "child", "board", "second-claim"))
        self.assertIsNone(self.report("2026-12-04", claim="second-claim"))
        self.assertTrue(self.store.assign("second", "other", "board", "second-claim"))
        self.assertIsNone(previous.report(
            "original", "child", "board", "first-claim", date(2026, 12, 4), "day", "Asia/Ho_Chi_Minh",
        ))
        self.assertEqual(self.report("2026-12-04", assignment="second",
                                     user="other", claim="second-claim")["seconds"], 0)
