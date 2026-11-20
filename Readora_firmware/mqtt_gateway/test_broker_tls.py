"""Loopback integration with a real TLS Mosquitto broker and synthetic boards."""

import json
import os
import queue
import secrets
import socket
import ssl
import subprocess
import tempfile
import threading
import time
import unittest
from http.server import ThreadingHTTPServer
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from gateway import Broker, Gateway, Handler
from test_gateway import Accounts, CONFIG, DEVICE_A, DEVICE_B


BROKER = os.environ.get("READORA_TEST_MOSQUITTO_BIN")
HIDDEN = getattr(subprocess, "CREATE_NO_WINDOW", 0)


def run(*args):
    result = subprocess.run(args, capture_output=True, text=True, creationflags=HIDDEN)
    if result.returncode:
        raise RuntimeError(result.stderr or result.stdout)


def port():
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        return probe.getsockname()[1]


def wait_until(condition):
    limit = time.monotonic() + 8
    while time.monotonic() < limit:
        if condition():
            return
        time.sleep(0.05)
    raise AssertionError("Local service did not start")


@unittest.skipUnless(BROKER, "Set READORA_TEST_MOSQUITTO_BIN for the TLS integration")
class BrokerIntegrationTest(unittest.TestCase):
    def test_retained_delivery_and_acl_through_https(self):
        import paho.mqtt.client as mqtt

        folder = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="readora-mqtt-")))
        cert, key = folder / "server.pem", folder / "server.key"
        run("openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2",
            "-subj", "/CN=Readora local QA", "-addext", "subjectAltName=IP:127.0.0.1",
            "-keyout", str(key), "-out", str(cert))

        names = ("readora-gateway", DEVICE_A, DEVICE_B)
        passwords = {name: secrets.token_hex(16) for name in names}
        passwd = folder / "passwd"
        for index, name in enumerate(names):
            options = ("-b", "-c") if index == 0 else ("-b",)
            run(str(Path(BROKER).with_name("mosquitto_passwd.exe")), *options,
                str(passwd), name, passwords[name])
        template = Path(__file__).with_name("mosquitto.acl.example").read_text(encoding="utf-8")
        header, block = template.split("user rd-000000000000", 1)
        acl = folder / "acl"
        acl.write_text(header + "".join(
            ("user rd-000000000000" + block).replace("rd-000000000000", device)
            for device in (DEVICE_A, DEVICE_B)
        ), encoding="utf-8")
        mqtt_port = port()
        conf = folder / "mosquitto.conf"
        conf.write_text(
            f"listener {mqtt_port} 127.0.0.1\nallow_anonymous false\n"
            f"password_file {passwd.as_posix()}\nacl_file {acl.as_posix()}\n"
            f"certfile {cert.as_posix()}\nkeyfile {key.as_posix()}\n",
            encoding="utf-8",
        )
        with (folder / "broker.log").open("w") as log:
            process = subprocess.Popen([BROKER, "-c", str(conf)], stdout=log,
                                       stderr=subprocess.STDOUT, creationflags=HIDDEN)
        self.addCleanup(self.stop_process, process)
        self.enterContext(patch.dict(os.environ, {
            "READORA_MQTT_HOST": "127.0.0.1", "READORA_MQTT_PORT": str(mqtt_port),
            "READORA_MQTT_GATEWAY_USER": names[0],
            "READORA_MQTT_GATEWAY_PASSWORD": passwords[names[0]],
            "READORA_MQTT_CA": str(cert),
        }))
        broker = Broker()
        self.addCleanup(broker._mqtt.loop_stop)
        self.addCleanup(broker._mqtt.disconnect)
        try:
            wait_until(lambda: broker.connected)
        except AssertionError as error:
            raise AssertionError((folder / "broker.log").read_text(encoding="utf-8")) from error
        accounts = Accounts()
        accounts.settings = CONFIG.copy()
        endpoint = self.enterContext(ThreadingHTTPServer(("127.0.0.1", 0), type(
            "LocalHandler", (Handler,), {"gateway": Gateway(accounts, broker)},
        )))
        server_tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        server_tls.load_cert_chain(cert, key)
        endpoint.socket = server_tls.wrap_socket(endpoint.socket, server_side=True)
        thread = threading.Thread(target=endpoint.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(endpoint.shutdown)

        def api(path, token, payload):
            request = Request(f"https://127.0.0.1:{endpoint.server_port}/v1/{path}",
                              data=json.dumps(payload).encode(),
                              headers={"Authorization": f"Bearer {token}"})
            with urlopen(request, context=ssl.create_default_context(cafile=str(cert)),
                         timeout=8) as response:
                return json.load(response)

        def connect(device):
            client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, protocol=mqtt.MQTTv5)
            client.username_pw_set(device, passwords[device])
            client.tls_set(ca_certs=str(cert))
            client.connect("127.0.0.1", mqtt_port, 10)
            received, acknowledgments = queue.Queue(), queue.Queue()
            client.on_message = lambda _c, _u, msg: received.put(msg)
            client.on_publish = lambda _c, _u, _m, reason, _p: acknowledgments.put(reason)
            client.loop_start()
            self.addCleanup(client.loop_stop)
            self.addCleanup(client.disconnect)
            wait_until(client.is_connected)
            return client, received, acknowledgments

        def retained(messages, topic, payload):
            message = messages.get(timeout=5)
            self.assertEqual((topic, 1, True), (message.topic, message.qos, message.retain))
            self.assertEqual(payload, json.loads(message.payload))

        topic = f"readora/v1/{DEVICE_A}"
        self.assertTrue(api("command", "alice", {
            "deviceId": DEVICE_A, "action": "config", "config": CONFIG,
        })["accepted"])
        wrong, forbidden_reads, wrong_pubacks = connect(DEVICE_B)
        wrong.subscribe(topic + "/config/set", qos=1)
        wrong.publish(topic + "/status", '{"online":true}', qos=1)
        self.assertTrue(wrong_pubacks.get(timeout=5).is_failure)
        with self.assertRaises(queue.Empty):
            forbidden_reads.get(timeout=0.5)
        with self.assertRaises(HTTPError) as forbidden:
            api("command", "bob", {"deviceId": DEVICE_A, "action": "light", "mode": "off"})
        self.assertEqual(403, forbidden.exception.code)

        board, messages, board_pubacks = connect(DEVICE_A)
        board.subscribe(topic + "/config/set", qos=1)
        retained(messages, topic + "/config/set", CONFIG)
        board.publish(topic + "/status", '{"online":true,"fw":"test"}', qos=1)
        self.assertFalse(board_pubacks.get(timeout=5).is_failure)
        board.publish(topic + "/config/set", '{}', qos=1)
        self.assertTrue(board_pubacks.get(timeout=5).is_failure)
        board.disconnect()
        board.loop_stop()

        ending = {"deviceId": DEVICE_A, "action": "session", "state": "ended",
                  "sessionId": "finished"}
        api("command", "alice", ending)
        board, messages, _ = connect(DEVICE_A)
        board.subscribe(topic + "/session", qos=1)
        retained(messages, topic + "/session", {"state": "ended", "sessionId": "finished"})
        accounts.current = {"deviceId": DEVICE_A, "sessionId": "new",
                            "state": "running", "bookTitle": None}
        self.assertTrue(api("command", "alice", ending)["superseded"])
        with self.assertRaises(queue.Empty):
            messages.get(timeout=0.5)

    @staticmethod
    def stop_process(process):
        if process.poll() is None:
            process.terminate()
            process.wait(timeout=5)