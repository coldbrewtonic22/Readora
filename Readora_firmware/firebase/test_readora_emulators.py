"""Exercise seed/IoT authorization against the local Firebase Emulator."""

import json
import sys
import threading
from http.server import ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from demo_seed_server import FIRESTORE, Handler, Seed, call

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "mqtt_gateway"))
from gateway import Firebase, Gateway, ApiError  # noqa: E402


SIGNUP = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key"
LOOKUP = SIGNUP.replace("signUp", "lookup")
A = "rd-aaaaaaaaaaaa"
B = "rd-bbbbbbbbbbbb"


def seed(path, name_fields):
    body = json.dumps({"fields": name_fields}).encode()
    request = Request(f"{FIRESTORE}/{path}", method="PATCH", data=body,
                      headers={"Content-Type": "application/json", "Authorization": "Bearer owner"})
    with urlopen(request, timeout=5) as reply:
        return json.load(reply)


def account(email, role):
    response = call(SIGNUP, {"email": email, "password": "Local-Readora-Test-123", "returnSecureToken": True}, token=None)
    seed(f"users/{response['localId']}", {
        "role": {"stringValue": role}, "status": {"stringValue": "active"},
    })
    return response["localId"], response["idToken"]


def api(url, token, body):
    try:
        request = Request(url, data=json.dumps(body).encode(), headers={
            "Content-Type": "application/json", "Authorization": f"Bearer {token}",
        })
        with urlopen(request, timeout=18) as response:
            return response.status
    except HTTPError as error:
        return error.code


class StubMQTT:
    connected = True

    def __init__(self):
        self.messages = []

    def read(self, ids, admin=False):
        return {item: {"online": True} if admin else {"online": True, "present": True} for item in ids}

    def send(self, topic, payload, retain):
        self.messages.append((topic, payload, retain))


def expect_denied(action, status=403):
    try:
        action()
    except ApiError as error:
        assert error.status == status, error
    else:
        raise AssertionError("Unauthorized request accepted")


def main(path):
    target, demo = account("seed-readora@example.test", "user")
    other, reader = account("reader-readora@example.test", "user")
    _, admin = account("admin-readora@example.test", "admin")
    Handler.seed = Seed(target)
    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        running = threading.Thread(target=server.serve_forever, daemon=True)
        running.start()
        try:
            base = f"http://127.0.0.1:{server.server_port}"
            payload = json.loads(Path(path).read_text(encoding="utf-8"))
            assert api(base + "/demo/eligible", reader, {}) == 403
            assert api(base + "/demo/seed", reader, payload) == 403
            assert api(base + "/demo/seed", demo, payload) == 200, "seed commit"
            assert api(base + "/demo/seed", demo, payload) == 200, "idempotent reseed"
            profile = call(f"{FIRESTORE}/users/{target}", token=demo)
            stats = profile["fields"]["stats"]["mapValue"]["fields"]
            assert stats["totalBooks"]["integerValue"] == "22"
            assert stats["entryCount"]["integerValue"] == "142"
            assert stats["currentStreak"]["integerValue"] == "12"
            assert stats["longestStreak"]["integerValue"] == "21"
            entries = list(Handler.seed.list_documents("entries"))
            books = list(Handler.seed.list_documents("books"))
            assert len(entries) == 142 and len(books) == 22
            assert call(f"{FIRESTORE}/users/{target}/entries", token=demo)["documents"]
            for unauthorized in (reader, admin):
                request = Request(f"{FIRESTORE}/users/{target}/entries", headers={
                    "Authorization": f"Bearer {unauthorized}",
                })
                try:
                    with urlopen(request, timeout=5):
                        raise AssertionError("T15: another account could list private entries")
                except HTTPError as error:
                    assert error.code == 403
            print("PASS T15: another reader and an admin cannot list private entries.")
            assert api(base + "/demo/eligible", admin, {}) == 403
            print("PASS: dedicated emulator account seeded twice, verifies 22 books, 142 entries and streak 12/21.")
        finally:
            server.shutdown()
            running.join()

    for identifier, uid in ((A, target), (B, other)):
        seed(f"devices/{identifier}", {"ownerUid": {"stringValue": uid}})
    firebase = Firebase("demo-readora", "demo-key")
    firebase.auth = LOOKUP
    firebase.root = FIRESTORE
    transport = StubMQTT()
    gateway = Gateway(firebase, transport)
    assert gateway.dispatch("/v1/device", {"deviceId": A}, demo)["devices"][A]["present"]
    expect_denied(lambda: gateway.dispatch("/v1/device", {"deviceId": A}, reader))
    expect_denied(lambda: gateway.dispatch("/v1/device", {"deviceId": A}, admin))
    statuses = gateway.dispatch("/v1/status", {}, admin)["devices"]
    assert set(statuses) == {A, B}
    assert all("present" not in row for row in statuses.values())
    gateway.dispatch("/v1/command", {"deviceId": B, "action": "admin_test"}, admin)
    assert transport.messages[-1][0].endswith("/admin/test")
    expect_denied(lambda: gateway.dispatch("/v1/command", {"deviceId": B, "action": "admin_test"}, reader))
    session = f"users/{other}/sessions/read-current"
    fields = {
        "status": {"stringValue": "active"}, "kind": {"stringValue": "read"},
        "deviceId": {"stringValue": B}, "bookTitle": {"stringValue": "QA read"},
        "pauses": {"arrayValue": {"values": [
            {"mapValue": {"fields": {"end": {"nullValue": None}}}},
        ]}},
    }
    seed(session, fields)
    assert firebase.active_read(other, reader)["state"] == "paused"
    expect_denied(lambda: firebase.active_read(other, admin))
    old_end = {"deviceId": B, "action": "session", "state": "ended", "sessionId": "read-old"}
    assert gateway.dispatch("/v1/command", old_end, reader)["superseded"]
    gateway.dispatch("/v1/command", {**old_end, "sessionId": "read-current", "state": "running"}, reader)
    assert transport.messages[-1][1]["state"] == "paused"
    seed(session, {**fields, "status": {"stringValue": "done"}})
    gateway.dispatch("/v1/command", old_end, reader)
    assert transport.messages[-1][1]["state"] == "ended" and transport.messages[-1][2]
    print("PASS: retained ending reconciles the real Firestore active read without Admin access.")

    seed(f"devices/{A}", {"ownerUid": {"stringValue": other}})
    expect_denied(lambda: gateway.dispatch("/v1/device", {"deviceId": A}, demo))
    seed(f"users/{other}", {"role": {"stringValue": "user"}, "status": {"stringValue": "locked"}})
    expect_denied(lambda: gateway.dispatch("/v1/device", {"deviceId": A}, reader))
    print("PASS: real Auth and Firestore Emulator tokens enforce owner/admin/locked and revoked-device access.")


if __name__ == "__main__":
    main(sys.argv[1])
