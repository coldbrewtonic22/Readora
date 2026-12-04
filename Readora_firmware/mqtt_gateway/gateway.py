"""Authenticate each app request and relay only authorized device operations."""

import json
import os
import re
import ssl
import threading
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen
from zoneinfo import ZoneInfoNotFoundError

from family_presence import FamilyPresence

DEVICE_ID = re.compile(r"rd-[a-z0-9]{12}")
PREFIX = "readora/v1/"
TOPICS = {"status", "presence", "light/state"}
MODES = {"off", "welcome", "reading", "auto", "test"}


class ApiError(Exception):
    def __init__(self, status):
        self.status = status


def request_json(url, *, token=None, body=None):
    headers = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    try:
        with urlopen(Request(url, headers=headers, data=data), timeout=4) as reply:
            return json.load(reply)
    except HTTPError as error:
        raise ApiError(error.code if error.code in (400, 401, 403, 404) else 503) from error
    except (URLError, TimeoutError, ValueError) as error:
        raise ApiError(503) from error


class Firebase:
    def __init__(self, project, key):
        self.auth = "https://identitytoolkit.googleapis.com/v1/accounts:lookup?" + urlencode({"key": key})
        self.root = f"https://firestore.googleapis.com/v1/projects/{quote(project, safe='')}/databases/(default)/documents"

    def account(self, token):
        try:
            accounts = request_json(self.auth, body={"idToken": token}).get("users", [])
        except ApiError as error:
            if error.status in (400, 401, 403, 404):
                raise ApiError(401) from error
            raise
        if len(accounts) != 1 or accounts[0].get("disabled"):
            raise ApiError(401)
        uid = accounts[0].get("localId")
        if not uid:
            raise ApiError(401)
        profile = self.document(f"users/{quote(uid, safe='')}", token)
        role = profile.get("role", {}).get("stringValue")
        if profile.get("status", {}).get("stringValue") != "active" or role not in {"user", "admin"}:
            raise ApiError(403)
        return uid, role

    def document(self, path, token):
        return request_json(f"{self.root}/{path}", token=token).get("fields", {})

    def active_read(self, uid, token):
        parent = f"{self.root}/users/{quote(uid, safe='')}"
        rows = request_json(parent + ":runQuery", token=token, body={
            "structuredQuery": {
                "from": [{"collectionId": "sessions"}],
                "select": {"fields": [{"fieldPath": field} for field in (
                    "kind", "deviceId", "pauses", "bookTitle",
                )]},
                "where": {"fieldFilter": {
                    "field": {"fieldPath": "status"},
                    "op": "EQUAL",
                    "value": {"stringValue": "active"},
                }},
                "limit": 1,
            },
        })
        document = next((row["document"] for row in rows if "document" in row), None)
        if document is None:
            return None
        fields = document["fields"]
        if fields.get("kind", {}).get("stringValue") != "read":
            return None
        pauses = fields.get("pauses", {}).get("arrayValue", {}).get("values", [])
        last_pause = pauses[-1]["mapValue"]["fields"] if pauses else {}
        paused = "nullValue" in last_pause.get("end", {})
        return {
            "deviceId": fields.get("deviceId", {}).get("stringValue"),
            "sessionId": document["name"].rsplit("/", 1)[-1],
            "state": "paused" if paused else "running",
            "bookTitle": fields.get("bookTitle", {}).get("stringValue"),
        }

    def devices(self, token):
        page_token = None
        while True:
            query = {"pageSize": 100}
            if page_token:
                query["pageToken"] = page_token
            page = request_json(f"{self.root}/devices?{urlencode(query)}", token=token)
            for document in page.get("documents", []):
                identifier = document["name"].rsplit("/", 1)[-1]
                if DEVICE_ID.fullmatch(identifier):
                    yield identifier
            page_token = page.get("nextPageToken")
            if not page_token:
                return


def bounded_int(value, bottom, top):
    return type(value) is int and bottom <= value <= top


def command(data, admin):
    action = data.get("action")
    if action == "admin_test":
        if not admin:
            raise ApiError(403)
        return "admin/test", {"mode": "test"}, False
    if action == "light":
        mode = data.get("mode")
        brightness = data.get("brightness")
        if not isinstance(mode, str) or mode not in MODES or (
            brightness is not None and not bounded_int(brightness, 0, 255)
        ):
            raise ApiError(400)
        value = {"mode": mode}
        if brightness is not None:
            value["brightness"] = brightness
        return "light/set", value, False
    if action == "session":
        state = data.get("state")
        if state not in ("running", "paused", "ended"):
            raise ApiError(400)
        value = {"state": state}
        for key, limit in (("sessionId", 128), ("bookTitle", 256)):
            text = data.get(key)
            if text is not None:
                if not isinstance(text, str) or len(text) > limit:
                    raise ApiError(400)
                value[key] = text
        return "session", value, True
    if action == "config":
        config = data.get("config")
        bounds = {"awayTimeoutSec": (60, 600), "luxThreshold": (0, 10000),
                  "readingBrightness": (0, 255)}
        if not isinstance(config, dict) or set(config) != set(bounds) | {"welcomeEnabled"}:
            raise ApiError(400)
        if not all(bounded_int(config[key], *limit) for key, limit in bounds.items()):
            raise ApiError(400)
        if type(config["welcomeEnabled"]) is not bool:
            raise ApiError(400)
        return "config/set", config, True
    raise ApiError(400)


class Gateway:
    def __init__(self, accounts, broker, family=None):
        self.accounts, self.broker = accounts, broker
        self.family = family
        self._locks = tuple(threading.Lock() for _ in range(32))
        self._sent_config = {}

    def _device_fields(self, device, token):
        try:
            fields = self.accounts.document(f"devices/{device}", token)
        except ApiError as error:
            if error.status in (403, 404):
                raise ApiError(403) from error
            raise
        if not fields:
            raise ApiError(403)
        return fields

    def _sync_config(self, device, fields, *, required):
        saved = fields.get("settings", {}).get("mapValue", {}).get("fields", {})
        if not saved and not required:
            return
        try:
            config = {
                key: value["booleanValue"] if key == "welcomeEnabled" else int(value["integerValue"])
                for key, value in saved.items()
            }
        except (KeyError, TypeError, ValueError) as error:
            raise ApiError(409) from error
        suffix, payload, retain = command({"action": "config", "config": config}, False)
        signature = (getattr(self.broker, "generation", 0), payload)
        if self._sent_config.get(device) != signature:
            self.broker.send(f"{PREFIX}{device}/{suffix}", payload, retain)
            self._sent_config[device] = signature

    def dispatch(self, path, data, token):
        uid, role = self.accounts.account(token)
        if path in ("/v1/family-assign", "/v1/family-report"):
            return self.family_request(path, data, token, uid)
        if path == "/v1/status":
            if role != "admin":
                raise ApiError(403)
            states = self.broker.read(self.accounts.devices(token), admin=True)
            return {"devices": states, "connected": self.broker.connected}

        device = data.get("deviceId")
        if not isinstance(device, str) or not DEVICE_ID.fullmatch(device):
            raise ApiError(400)
        with self._locks[hash(device) % len(self._locks)]:
            fields = self._device_fields(device, token)
            owner = fields.get("ownerUid", {}).get("stringValue") == uid
            if path == "/v1/device":
                if not owner:
                    raise ApiError(403)
                if self.broker.connected:
                    try:
                        self._sync_config(device, fields, required=False)
                    except ApiError:
                        # Telemetry still works when the broker rejects configuration.
                        pass
                return {"devices": self.broker.read((device,)), "connected": self.broker.connected}
            if path != "/v1/command":
                raise ApiError(404)
            action = data.get("action")
            if action == "admin_test":
                if role != "admin":
                    raise ApiError(403)
            elif not owner:
                raise ApiError(403)
            suffix, payload, retained = command(data, role == "admin")
            if action == "config":
                self._sync_config(device, fields, required=True)
            elif action == "session":
                active = self.accounts.active_read(uid, token)
                current = active if active and active["deviceId"] == device else None
                if payload["state"] == "ended":
                    if current:
                        return {"accepted": True, "superseded": True}
                elif not current or current["sessionId"] != payload.get("sessionId"):
                    return {"accepted": True, "superseded": True}
                else:
                    payload = {
                        key: current[key] for key in ("state", "sessionId", "bookTitle")
                        if current[key] is not None
                    }
                self.broker.send(f"{PREFIX}{device}/{suffix}", payload, retained)
            else:
                self.broker.send(f"{PREFIX}{device}/{suffix}", payload, retained)
            return {"accepted": True}

    def family_request(self, path, data, token, uid):
        if self.family is None:
            raise ApiError(503)
        assign = path == "/v1/family-assign"
        child = uid if assign else data.get("childUid")
        if not isinstance(child, str) or not re.fullmatch(r"[a-zA-Z0-9_-]{1,128}", child):
            raise ApiError(400)
        try:
            fields = self.accounts.document(f"familyCorners/{child}", token)
        except ApiError as error:
            if error.status in (403, 404):
                raise ApiError(403) from error
            raise
        assignment = fields.get("assignmentId", {}).get("stringValue")
        device = fields.get("deviceId", {}).get("stringValue")
        zone = fields.get("timeZone", {}).get("stringValue")
        claim = fields.get("claimedAt", {}).get("timestampValue")
        if not assignment or not device or not zone or not claim:
            raise ApiError(403)
        if assign:
            if not self.family.assign(assignment, child, device, claim):
                raise ApiError(409)
            return {"accepted": True}
        try:
            day = date.fromisoformat(data.get("date", ""))
            if not 2020 <= day.year <= 2100:
                raise ValueError("Invalid year")
            report = self.family.report(assignment, child, device, claim, day, data.get("period"), zone)
        except (ValueError, TypeError, ZoneInfoNotFoundError) as error:
            raise ApiError(400) from error
        if report is None:
            raise ApiError(409)
        return report


class Broker:
    _family = None

    def __init__(self, family=None):
        import paho.mqtt.client as mqtt

        self._data = {}
        self._lock = threading.Lock()
        self._family = family
        self.generation = 0
        self._mqtt = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
        self._mqtt.username_pw_set(os.environ["READORA_MQTT_GATEWAY_USER"],
                                   os.environ["READORA_MQTT_GATEWAY_PASSWORD"])
        context = ssl.create_default_context(cafile=os.environ.get("READORA_MQTT_CA") or None)
        self._mqtt.tls_set_context(context)
        self._mqtt.on_connect = self._connected
        self._mqtt.on_disconnect = self._disconnected
        self._mqtt.on_message = self._message
        self._mqtt.reconnect_delay_set(min_delay=1, max_delay=30)
        self._mqtt.connect_async(os.environ["READORA_MQTT_HOST"],
                                 int(os.environ.get("READORA_MQTT_PORT", "8883")), keepalive=30)
        self._mqtt.loop_start()

    @property
    def connected(self):
        return self._mqtt.is_connected()

    def _connected(self, client, _, flags, reason_code, properties):
        if not reason_code.is_failure:
            self.generation += 1
            client.subscribe([(PREFIX + "+/" + suffix, 1) for suffix in sorted(TOPICS)])

    def _disconnected(self, client, _, flags, reason_code, properties):
        with self._lock:
            self._data.clear()
        if self._family is not None:
            self._family.offline()

    def _message(self, client, _, message):
        if not message.topic.startswith(PREFIX):
            return
        identifier, _, suffix = message.topic[len(PREFIX):].partition("/")
        if not DEVICE_ID.fullmatch(identifier) or suffix not in TOPICS or len(message.payload) > 1024:
            return
        try:
            data = json.loads(message.payload)
        except (UnicodeError, ValueError):
            return
        if not isinstance(data, dict):
            return
        with self._lock:
            received = self._data.setdefault(identifier, {})
            if suffix == "status" and "fw" not in data:
                firmware = received.get("status", {}).get("fw")
                if firmware is not None:
                    data["fw"] = firmware
            if suffix == "status" and data.get("online") is False:
                received.pop("presence", None)
            received[suffix] = data
        if self._family is not None and not message.retain:
            if suffix == "status" and data.get("online") is False:
                self._family.offline(identifier)
            elif suffix == "presence":
                present = data.get("present")
                self._family.sample(identifier, present if type(present) is bool else None,
                                    data.get("sampleAt"), data.get("since"))

    def read(self, identifiers, admin=False):
        def copy(identifier):
            data = self._data.get(identifier, {})
            status = data.get("status", {})
            state = {"online": self.connected and status.get("online") is True}
            firmware = status.get("fw")
            if isinstance(firmware, str) and len(firmware) <= 50:
                state["fw"] = firmware
            if admin or not state["online"]:
                return state
            presence = data.get("presence", {})
            light = data.get("light/state", {})
            if type(presence.get("present")) is bool:
                state["present"] = presence["present"]
            for key, source, top in (("since", presence, 4102444800),
                                     ("lux", presence, 100000),
                                     ("brightness", light, 255)):
                if bounded_int(source.get(key), 0, top):
                    state[key] = source[key]
            mode = light.get("mode")
            if isinstance(mode, str) and mode in MODES:
                state["mode"] = mode
            return state
        registered = list(identifiers)
        with self._lock:
            return {identifier: copy(identifier) for identifier in registered}

    def send(self, topic, payload, retain):
        if not self.connected:
            raise ApiError(503)
        try:
            queued = self._mqtt.publish(topic, json.dumps(payload, ensure_ascii=False, separators=(",", ":")), qos=1, retain=retain)
            queued.wait_for_publish(timeout=3)
            if not queued.is_published():
                raise ApiError(503)
        except (RuntimeError, ValueError) as error:
            raise ApiError(503) from error


class Handler(BaseHTTPRequestHandler):
    gateway = None

    def log_message(self, *_):
        # The reverse proxy can record status and timing without headers.
        pass

    def do_POST(self):
        try:
            auth = self.headers.get("Authorization", "")
            if not auth.startswith("Bearer ") or len(auth) > 8192:
                raise ApiError(401)
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 4096:
                raise ApiError(400)
            payload = json.loads(self.rfile.read(size))
            if not isinstance(payload, dict):
                raise ApiError(400)
            value = self.gateway.dispatch(self.path, payload, auth[7:])
            self.respond(200, value)
        except ApiError as error:
            self.respond(error.status, {"error": "request_denied"})
        except (ValueError, OSError):
            self.respond(400, {"error": "invalid_request"})

    def respond(self, status, value):
        content = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)


if __name__ == "__main__":
    family = FamilyPresence(os.environ.get("READORA_FAMILY_DB", "family-presence.sqlite3"))
    Handler.gateway = Gateway(Firebase(os.environ["READORA_FIREBASE_PROJECT_ID"],
                                      os.environ["READORA_FIREBASE_API_KEY"]), Broker(family), family)
    ThreadingHTTPServer(("127.0.0.1", int(os.environ.get("READORA_GATEWAY_PORT", "8753"))),
                        Handler).serve_forever()
