"""Seed one dedicated user in the local demo-readora Firebase Emulator."""

import argparse
import json
import re
from collections import defaultdict
from datetime import date, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen


ROOT = "projects/demo-readora/databases/(default)/documents"
AUTH = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:lookup?key=demo-key"
FIRESTORE = f"http://127.0.0.1:8080/v1/{ROOT}"
PATH = re.compile(r"(books|entries|sessions|checkins)/[a-zA-Z0-9_-]{1,128}")


class Error(Exception):
    def __init__(self, status):
        self.status = status


def call(url, data=None, token="owner"):
    headers = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if data is not None:
        data = json.dumps(data).encode()
        headers["Content-Type"] = "application/json"
    try:
        with urlopen(Request(url, data=data, headers=headers), timeout=8) as response:
            return json.load(response)
    except HTTPError as error:
        detail = json.load(error).get("error", {})
        if isinstance(detail, dict) and detail.get("status") in {"ABORTED", "FAILED_PRECONDITION"}:
            raise Error(409) from error
        raise Error(403 if error.code in (401, 403, 404) else 503) from error
    except (TimeoutError, URLError, ValueError) as error:
        raise Error(503) from error


def encode(value):
    if value is None:
        return {"nullValue": None}
    if type(value) is bool:
        return {"booleanValue": value}
    if type(value) is int:
        return {"integerValue": str(value)}
    if type(value) is float:
        return {"doubleValue": value}
    if isinstance(value, str):
        return {"stringValue": value}
    if isinstance(value, list):
        return {"arrayValue": {"values": [encode(item) for item in value]}}
    if isinstance(value, dict):
        if set(value) == {"@timestamp"}:
            return {"timestampValue": value["@timestamp"]}
        return {"mapValue": {"fields": fields(value)}}
    raise Error(400)


def fields(value):
    return {key: encode(item) for key, item in value.items()}


def validate(payload):
    docs = payload.get("documents")
    stats = payload.get("stats")
    if not isinstance(docs, dict) or not isinstance(stats, dict):
        raise Error(400)
    if len(docs) >= 500:
        raise Error(413)
    grouped = defaultdict(dict)
    for path, value in docs.items():
        if not PATH.fullmatch(path) or not isinstance(value, dict):
            raise Error(400)
        collection, identifier = path.split("/")
        grouped[collection][identifier] = value
    books, entries = grouped["books"], grouped["entries"]
    sessions, checkins = grouped["sessions"], grouped["checkins"]
    if len(books) != 22 or len(entries) != 142:
        raise Error(400)
    if any(item.get("bookId") not in books for item in entries.values()):
        raise Error(400)
    slot = sessions.get("_active", {}).get("sessionId")
    validated_days = defaultdict(lambda: [0, 0])
    for key, item in sessions.items():
        if key == "_active":
            continue
        if item.get("bookId") not in books:
            raise Error(400)
        if item.get("status") == "active" and key == slot:
            continue
        if item.get("status") != "completed" or type(item.get("activeSec")) is not int or item["activeSec"] < 0:
            raise Error(400)
        index = {"read": 0, "listen": 1}.get(item.get("kind"))
        if index is None or item.get("localDate") not in checkins:
            raise Error(400)
        validated_days[item["localDate"]][index] += item["activeSec"]
    if slot not in sessions or sessions[slot].get("status") != "active":
        raise Error(400)
    qualified = set()
    for day, item in checkins.items():
        if [item.get("autoReadSec"), item.get("autoListenSec")] != validated_days[day]:
            raise Error(400)
        if item.get("qualified") is True:
            qualified.add(date.fromisoformat(day))
    current = date.fromisoformat(sessions[slot]["localDate"])
    if current not in qualified:
        current -= timedelta(days=1)
    streak = 0
    while current in qualified:
        streak += 1
        current -= timedelta(days=1)
    longest = run = 0
    previous = None
    for day in sorted(qualified):
        run = run + 1 if previous and day - previous == timedelta(days=1) else 1
        longest = max(longest, run)
        previous = day
    expected = {"totalBooks": len(books), "entryCount": len(entries),
                "finishedBooks": sum(item.get("status") == "finished" for item in books.values()),
                "totalReadingSec": sum(read for read, _ in validated_days.values()),
                "totalListeningSec": sum(listen for _, listen in validated_days.values()),
                "currentStreak": streak, "longestStreak": longest}
    if expected != stats:
        raise Error(400)
    return docs, expected


class Seed:
    def __init__(self, uid):
        if not re.fullmatch(r"[A-Za-z0-9_-]{1,128}", uid):
            raise ValueError("Invalid emulator demo user ID")
        self.uid = uid
        self.root = f"users/{quote(uid, safe='')}"

    def account(self, token):
        users = call(AUTH, {"idToken": token}, token=None).get("users", [])
        if len(users) != 1 or users[0].get("localId") != self.uid or users[0].get("disabled"):
            raise Error(403)
        account = call(f"{FIRESTORE}/{self.root}")
        profile = account.get("fields", {})
        if (profile.get("role", {}).get("stringValue") != "user" or
                profile.get("status", {}).get("stringValue") != "active"):
            raise Error(403)
        return account

    def list_documents(self, collection):
        token = None
        while True:
            params = {"pageSize": 100}
            if token:
                params["pageToken"] = token
            page = call(f"{FIRESTORE}/{self.root}/{collection}?{urlencode(params)}")
            yield from page.get("documents", [])
            token = page.get("nextPageToken")
            if not token:
                return

    def commit(self, account, selection):
        docs, stats = validate(selection)
        staged = {f"{ROOT}/{self.root}/{name}": fields(row) for name, row in docs.items()}
        existing = []
        for collection in ("books", "entries", "sessions", "checkins"):
            for item in self.list_documents(collection):
                if collection == "books" and "stringValue" in item.get("fields", {}).get("tagId", {}):
                    raise Error(422)
                existing.append(item)
        extras = [item for item in existing if item["name"] not in staged]
        if len(staged) + len(extras) + 1 > 500:
            raise Error(413)
        old = {item["name"]: item["updateTime"] for item in existing}
        writes = [
            {"update": {"name": name, "fields": value},
             "currentDocument": {"updateTime": old[name]} if name in old else {"exists": False}}
            for name, value in staged.items()
        ] + [
            {"delete": item["name"], "currentDocument": {"updateTime": item["updateTime"]}}
            for item in extras
        ]
        writes.append({
            "update": {"name": account["name"], "fields": fields({"stats": stats})},
            "updateMask": {"fieldPaths": ["stats"]},
            "updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
            "currentDocument": {"updateTime": account["updateTime"]},
        })
        call(f"{FIRESTORE}:commit", {"writes": writes})


class Handler(BaseHTTPRequestHandler):
    seed = None

    def log_message(self, *_):
        pass

    def do_POST(self):
        try:
            authorization = self.headers.get("Authorization", "")
            if not authorization.startswith("Bearer ") or len(authorization) > 8192:
                raise Error(403)
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 1_000_000:
                raise Error(413)
            selection = json.loads(self.rfile.read(length))
            if not isinstance(selection, dict):
                raise Error(400)
            account = self.seed.account(authorization[7:])
            if self.path == "/demo/seed":
                self.seed.commit(account, selection)
            elif self.path != "/demo/eligible":
                raise Error(404)
            status = 200
        except Error as error:
            status = error.status
        except (KeyError, ValueError, TypeError):
            status = 400
        body = json.dumps({"status": status}).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--uid", required=True, help="UID of the dedicated demo-readora emulator account")
    args = parser.parse_args()
    Handler.seed = Seed(args.uid)
    print("Readora demo seed service ready on 127.0.0.1:8762")
    ThreadingHTTPServer(("127.0.0.1", 8762), Handler).serve_forever()
