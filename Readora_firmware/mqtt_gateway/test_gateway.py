import unittest

from gateway import ApiError, Broker, Gateway


DEVICE_A = "rd-aaaaaaaaaaaa"
DEVICE_B = "rd-bbbbbbbbbbbb"


CONFIG = {
    "awayTimeoutSec": 240, "luxThreshold": 80,
    "readingBrightness": 155, "welcomeEnabled": True,
}


class Accounts:
    current = None
    settings = None

    def active_read(self, uid, token):
        return self.current
    def account(self, token):
        if token == "locked":
            raise ApiError(403)
        if token not in {"alice", "bob", "admin"}:
            raise ApiError(401)
        return token, "admin" if token == "admin" else "user"

    def document(self, path, token):
        owner = {DEVICE_A: "alice", DEVICE_B: "bob"}.get(path.split("/")[-1])
        if not owner:
            return {}
        fields = {"ownerUid": {"stringValue": owner}}
        if self.settings:
            fields["settings"] = {"mapValue": {"fields": {
                key: ({"booleanValue": v} if type(v) is bool else {"integerValue": str(v)})
                for key, v in self.settings.items()
            }}}
        return fields

    def devices(self, token):
        return [DEVICE_A, DEVICE_B]


class Relay:
    connected = True

    def __init__(self):
        self.sent = []

    def read(self, ids, admin=False):
        return {i: ({"online": True, "fw": "1.0.1"} if admin else {"present": True}) for i in ids}

    def send(self, topic, payload, retain):
        self.sent.append((topic, payload, retain))


class PermissionsTest(unittest.TestCase):
    def setUp(self):
        self.relay = Relay()
        self.gateway = Gateway(Accounts(), self.relay)

    def denied(self, path, payload, token, status=403):
        with self.assertRaises(ApiError) as error:
            self.gateway.dispatch(path, payload, token)
        self.assertEqual(status, error.exception.status)

    def test_owner_can_read_and_publish_only_to_their_device(self):
        message = {"deviceId": DEVICE_A, "action": "light", "mode": "reading"}
        self.assertTrue(self.gateway.dispatch("/v1/device", message, "alice")["devices"][DEVICE_A]["present"])
        self.assertTrue(self.gateway.dispatch("/v1/command", message, "alice")["accepted"])
        self.denied("/v1/device", message, "bob")
        self.denied("/v1/command", message, "bob")
        self.denied("/v1/command", message, "admin")
        self.assertEqual(1, len(self.relay.sent))

    def test_admin_gets_status_and_separate_test_topic(self):
        snapshot = self.gateway.dispatch("/v1/status", {}, "admin")["devices"]
        self.assertEqual({"online": True, "fw": "1.0.1"}, snapshot[DEVICE_B])
        self.denied("/v1/device", {"deviceId": DEVICE_A}, "admin")
        operation = {"deviceId": DEVICE_B, "action": "admin_test"}
        self.denied("/v1/command", operation, "bob")
        self.gateway.dispatch("/v1/command", operation, "admin")
        self.assertEqual((f"readora/v1/{DEVICE_B}/admin/test", {"mode": "test"}, False), self.relay.sent[0])

    def test_rejects_locked_bad_token_unregistered_and_invalid_payload(self):
        query = {"deviceId": DEVICE_A}
        self.denied("/v1/device", query, "locked")
        self.denied("/v1/device", query, "expired", 401)
        self.denied("/v1/status", {}, "alice")
        self.denied("/v1/command", {"deviceId": "rd-cccccccccccc", "action": "admin_test"}, "admin")
        self.denied("/v1/command", {"deviceId": DEVICE_A, "action": "light", "mode": []}, "alice", 400)
        self.assertEqual([], self.relay.sent)

    def test_config_uses_saved_settings_even_when_board_is_offline(self):
        self.gateway.accounts.settings = CONFIG.copy()
        pending = {"deviceId": DEVICE_A, "action": "config",
                   "config": {**CONFIG, "awayTimeoutSec": 180}}
        self.relay.connected = False
        self.gateway.dispatch("/v1/device", {"deviceId": DEVICE_A}, "alice")
        self.assertEqual([], self.relay.sent)
        self.relay.connected = True
        self.gateway.dispatch("/v1/command", pending, "alice")
        self.gateway.dispatch("/v1/device", {"deviceId": DEVICE_A}, "alice")
        self.assertEqual([(f"readora/v1/{DEVICE_A}/config/set", CONFIG, True)],
                         self.relay.sent)
        self.relay.generation = 2
        self.gateway.dispatch("/v1/device", {"deviceId": DEVICE_A}, "alice")
        self.assertEqual(2, len(self.relay.sent))

    def test_deferred_end_cannot_stop_new_read_and_publishes_after_it_finishes(self):
        action = {"deviceId": DEVICE_A, "action": "session", "state": "ended",
                  "sessionId": "previous"}
        self.gateway.accounts.current = {
            "deviceId": DEVICE_A, "state": "paused", "sessionId": "new", "bookTitle": "Demo",
        }
        result = self.gateway.dispatch("/v1/command", action, "alice")
        self.assertTrue(result["superseded"])
        self.assertEqual([], self.relay.sent)
        self.gateway.dispatch(
            "/v1/command", {**action, "state": "running", "sessionId": "new"}, "alice",
        )
        self.assertEqual("paused", self.relay.sent[-1][1]["state"])
        self.gateway.accounts.current = None
        self.gateway.dispatch("/v1/command", action, "alice")
        self.assertEqual((f"readora/v1/{DEVICE_A}/session",
                          {"state": "ended", "sessionId": "previous"}, True),
                         self.relay.sent[-1])

    def test_missing_presence_is_distinct_from_confirmed_absence(self):
        import threading
        from types import SimpleNamespace
        actual = object.__new__(Broker)
        actual._lock = threading.Lock()
        actual._mqtt = SimpleNamespace(is_connected=lambda: True)
        actual._data = {DEVICE_A: {"status": {"online": True}}}
        self.assertNotIn("present", actual.read([DEVICE_A])[DEVICE_A])
        actual._data[DEVICE_A]["presence"] = {"present": False}
        self.assertIs(actual.read([DEVICE_A])[DEVICE_A]["present"], False)
        for payload in (b'{"online":false}', b'{"online":true}'):
            message = SimpleNamespace(topic=f"readora/v1/{DEVICE_A}/status", payload=payload)
            actual._message(None, None, message)
        self.assertNotIn("present", actual.read([DEVICE_A])[DEVICE_A])

    def test_admin_projection_excludes_presence_even_with_retained_data(self):
        import threading
        from types import SimpleNamespace
        actual = object.__new__(Broker)
        actual._lock = threading.Lock()
        actual._mqtt = SimpleNamespace(is_connected=lambda: True)
        actual._data = {DEVICE_A: {
            "status": {"online": True, "fw": "1.0.1", "ip": "private"},
            "presence": {"present": True, "lux": 21},
            "light/state": {"mode": "reading", "brightness": 150},
        }}
        self.assertEqual({"online": True, "fw": "1.0.1"}, actual.read([DEVICE_A], admin=True)[DEVICE_A])
        self.assertEqual(21, actual.read([DEVICE_A])[DEVICE_A]["lux"])


if __name__ == "__main__":
    unittest.main()
