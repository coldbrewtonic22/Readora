"""Persist learning-corner visits independently of the Android app."""

import sqlite3
import threading
import time
from datetime import date, datetime, time as midnight, timedelta, timezone
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

MAX_HEARTBEAT_GAP = 90
LOCAL_ZONE = "Asia/Ho_Chi_Minh"


def report_window(day, period, zone):
    if period == "day":
        start, end = day, day + timedelta(days=1)
    elif period == "month":
        start = day.replace(day=1)
        end = (start.replace(day=28) + timedelta(days=4)).replace(day=1)
    elif period == "quarter":
        start = day.replace(day=1, month=1 + 3 * ((day.month - 1) // 3))
        end = date(start.year + start.month // 10, (start.month + 2) % 12 + 1, 1)
    else:
        raise ValueError("Invalid report period")
    return start, end


def load_zone(name):
    try:
        return ZoneInfo(name)
    except ZoneInfoNotFoundError:
        if name == LOCAL_ZONE:
            # The default has a fixed UTC+07 offset for the report dates.
            return timezone(timedelta(hours=7), name)
        raise


class FamilyPresence:
    def __init__(self, path, clock=time.time):
        self._clock = clock
        self._lock = threading.Lock()
        self._db = sqlite3.connect(path, check_same_thread=False)
        self._db.row_factory = sqlite3.Row
        self._db.executescript("""
            PRAGMA journal_mode = WAL;
            CREATE TABLE IF NOT EXISTS corner_assignment (
              id TEXT PRIMARY KEY,
              uid TEXT NOT NULL,
              device TEXT NOT NULL,
              claim TEXT NOT NULL,
              starts INTEGER NOT NULL,
              ends INTEGER,
              last_sample INTEGER,
              visit INTEGER,
              missing INTEGER
            );
            CREATE UNIQUE INDEX IF NOT EXISTS corner_device
              ON corner_assignment(device) WHERE ends IS NULL;
            CREATE UNIQUE INDEX IF NOT EXISTS corner_owner
              ON corner_assignment(uid) WHERE ends IS NULL;
            CREATE TABLE IF NOT EXISTS corner_interval (
              assignment TEXT NOT NULL REFERENCES corner_assignment(id),
              kind TEXT NOT NULL,
              starts INTEGER NOT NULL,
              ends INTEGER NOT NULL,
              PRIMARY KEY (assignment, kind, starts)
            );
        """)

    def now(self):
        return int(self._clock())

    def assign(self, identifier, uid, device, claim):
        now = self.now()
        with self._lock, self._db:
            existing = self._db.execute(
                "SELECT * FROM corner_assignment WHERE id=?", (identifier,)
            ).fetchone()
            if existing:
                return (
                    existing["uid"] == uid and existing["device"] == device
                    and existing["claim"] == claim and existing["ends"] is None
                )
            rows = self._db.execute(
                "SELECT * FROM corner_assignment WHERE ends IS NULL AND (uid=? OR device=?)",
                (uid, device),
            ).fetchall()
            for row in rows:
                self._finish(row, now)
            self._db.execute(
                "INSERT INTO corner_assignment(id, uid, device, claim, starts) VALUES (?, ?, ?, ?, ?)",
                (identifier, uid, device, claim, now),
            )
        return True

    def _interval(self, identifier, kind, start, end):
        if start is not None and end > start:
            self._db.execute(
                "INSERT OR IGNORE INTO corner_interval VALUES (?, ?, ?, ?)",
                (identifier, kind, start, end),
            )

    def _finish(self, row, now):
        last = row["last_sample"]
        if last is not None:
            self._interval(row["id"], "visit", row["visit"], min(now, last))
        self._interval(row["id"], "missing", row["missing"], now)
        self._db.execute(
            "UPDATE corner_assignment SET ends=?, visit=NULL, missing=NULL WHERE id=?",
            (now, row["id"]),
        )

    def _gap(self, row, when):
        last = row["last_sample"]
        start = row["starts"] if last is None else last
        if row["missing"] is not None or when < start:
            return
        self._interval(row["id"], "visit", row["visit"], start)
        self._db.execute(
            "UPDATE corner_assignment SET visit=NULL, missing=? WHERE id=?",
            (start, row["id"]),
        )

    def offline(self, device=None):
        with self._lock, self._db:
            query = "SELECT * FROM corner_assignment WHERE ends IS NULL"
            rows = self._db.execute(
                query if device is None else query + " AND device=?",
                () if device is None else (device,),
            ).fetchall()
            for row in rows:
                self._gap(row, self.now())

    def sample(self, device, present, at, since):
        if type(at) is not int or at < self.now() - MAX_HEARTBEAT_GAP or at > self.now() + 10:
            return
        with self._lock, self._db:
            row = self._db.execute(
                "SELECT * FROM corner_assignment WHERE device=? AND ends IS NULL", (device,)
            ).fetchone()
            if row is None or at < row["starts"]:
                return
            last = row["last_sample"]
            if last is not None and at <= last:
                return
            if present is None:
                self._gap(row, at)
                return
            missing = row["missing"]
            visit = row["visit"]
            if at - (last if last is not None else row["starts"]) > MAX_HEARTBEAT_GAP:
                self._gap(row, at)
                missing = last if last is not None else row["starts"]
                visit = None
            if missing is not None:
                self._interval(row["id"], "missing", missing, at)
            lower = at if missing is not None else (last if last is not None else at)
            change = max(lower, min(at, since)) if type(since) is int and since > 0 else at
            if present and visit is None:
                visit = change
            if not present and visit is not None:
                self._interval(row["id"], "visit", visit, change)
                visit = None
            self._db.execute(
                "UPDATE corner_assignment SET last_sample=?, visit=?, missing=NULL WHERE id=?",
                (at, visit, row["id"]),
            )

    def report(self, identifier, uid, device, claim, day, period, zone_name):
        zone = load_zone(zone_name)
        start_day, end_day = report_window(day, period, zone)
        stamp = lambda local_day: int(datetime.combine(local_day, midnight(), zone).timestamp())
        start, end = stamp(start_day), stamp(end_day)
        now = self.now()
        with self._lock, self._db:
            row = self._db.execute(
                """SELECT * FROM corner_assignment
                   WHERE id=? AND uid=? AND device=? AND claim=? AND ends IS NULL""",
                (identifier, uid, device, claim),
            ).fetchone()
            if row is None:
                return None
            last = row["last_sample"]
            if now - (last if last is not None else row["starts"]) > MAX_HEARTBEAT_GAP:
                self._gap(row, now)
                row = self._db.execute("SELECT * FROM corner_assignment WHERE id=?", (identifier,)).fetchone()
            intervals = [
                dict(item)
                for item in self._db.execute(
                    """SELECT kind, starts, ends FROM corner_interval
                       WHERE assignment=? AND starts<? AND ends>? ORDER BY starts""",
                    (identifier, end, start),
                )
            ]
            if row["visit"] is not None:
                intervals.append({"kind": "visit", "starts": row["visit"], "ends": now, "open": True})
            if row["missing"] is not None:
                intervals.append({"kind": "missing", "starts": row["missing"], "ends": now, "open": True})

        totals = []
        current = start_day
        while current < end_day:
            next_day = current + timedelta(days=1)
            day_start, day_end = stamp(current), stamp(next_day)
            visits = [
                item for item in intervals
                if item["kind"] == "visit" and item["starts"] < day_end and item["ends"] > day_start
            ]
            totals.append({
                "date": current.isoformat(),
                "seconds": sum(min(item["ends"], day_end) - max(item["starts"], day_start) for item in visits),
                "count": sum(day_start <= item["starts"] < day_end for item in visits),
                "missing": any(
                    item["kind"] == "missing" and item["starts"] < day_end and item["ends"] > day_start
                    for item in intervals
                ),
            })
            current = next_day
        return {
            "days": totals,
            "visitCount": sum(item["count"] for item in totals),
            "seconds": sum(item["seconds"] for item in totals),
            "current": row["visit"] is not None,
            "timeZone": zone_name,
            "intervals": [
                {
                    **item,
                    "startTime": datetime.fromtimestamp(item["starts"], zone).strftime("%H:%M:%S"),
                    "endTime": datetime.fromtimestamp(item["ends"], zone).strftime("%H:%M:%S"),
                }
                for item in intervals if item["starts"] < end and item["ends"] > start
            ] if period == "day" else [],
        }
