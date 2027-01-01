#!/usr/bin/env python3
"""Integration against an isolated dbus-run-session only; no real desktop IPC."""
import json
import os
from pathlib import Path
import select
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

from gi.repository import Gio, GLib

ROOT = Path(__file__).resolve().parents[1]
BUS = "org.freedesktop.Notifications"
OBJECT = "/org/freedesktop/Notifications"
DBUS = "org.freedesktop.DBus"


def connection():
    return Gio.DBusConnection.new_for_address_sync(
        os.environ["DBUS_SESSION_BUS_ADDRESS"],
        Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
        None, None)


def call(conn, destination, path, interface, method, signature, args, result):
    return conn.call_sync(destination, path, interface, method, GLib.Variant(signature, args),
                          GLib.VariantType.new(result), Gio.DBusCallFlags.NO_AUTO_START, 3000, None).unpack()


def bus(conn, method, signature, args, result):
    return call(conn, DBUS, "/org/freedesktop/DBus", DBUS, method, signature, args, result)[0]


class ReceiverTests(unittest.TestCase):
    def setUp(self):
        # Test runner must create a new private bus, not reuse a desktop session.
        path = os.environ.get("TIDE_TEST_PRIVATE_BUS_PATH", "")
        address = os.environ.get("DBUS_SESSION_BUS_ADDRESS", "")
        self.assertTrue(path.startswith("/tmp/tide-private-dbus.") and path.endswith("/bus"))
        self.assertTrue(address == "unix:path=" + path or address.startswith("unix:path=" + path + ","))
        self.assertTrue(stat.S_ISSOCK(os.lstat(path).st_mode))
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = Path(self.tmp.name)
        self.fixture = self.path / "noctalia-kwe"
        self.lock = self.path / "locked"
        self.enabled = self.path / "enabled"
        self.lock.write_text("false")
        self.enabled.write_text("false")
        self.fixture.write_text('''#!/bin/sh
case "$*" in
  'msg config-get notification.enable_daemon') cat "$TIDE_TEST_ENABLED" ;;
  'msg config-get notification') printf 'enable_daemon='; tr -d '\\n' < "$TIDE_TEST_ENABLED"; printf '\\nmonitors=[]\\nfollow_focused_output=false\\n' ;;
  'msg status') printf '{"locked":'; tr -d '\\n' < "$TIDE_TEST_LOCK"; printf '}\\n' ;;
  *) exit 1 ;;
esac
''')
        self.fixture.chmod(0o700)
        self.env = dict(os.environ, PATH=str(self.path) + ":" + os.environ["PATH"],
                        TIDE_TEST_LOCK=str(self.lock), TIDE_TEST_ENABLED=str(self.enabled),
                        TIDE_INDEPENDENT_NOTIFICATIONS="1", HOME=str(self.path), XDG_DATA_HOME=str(self.path))
        self.a, self.b = connection(), connection()
        self.addCleanup(self.a.close_sync, None)
        self.addCleanup(self.b.close_sync, None)
        self.assertFalse(bus(self.a, "NameHasOwner", "(s)", (BUS,), "(b)"))
        self.worker = None

    def launch(self):
        self.worker = subprocess.Popen(["/usr/bin/python3", str(ROOT / "services/independent_notification_server.py"), "42"],
                                       env=self.env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                       bufsize=0)
        self.buffer = b""
        self.addCleanup(self.clean_worker)

    def clean_worker(self):
        if self.worker.poll() is None:
            self.worker.terminate()
        try:
            self.worker.communicate(timeout=5)
        except subprocess.TimeoutExpired:
            self.worker.kill()
            self.worker.communicate()

    def command(self, **msg):
        self.worker.stdin.write((json.dumps(dict(generation=42, dndEpoch=0) | msg) + "\n").encode())
        self.worker.stdin.flush()

    def packet(self, predicate, timeout=6):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if b"\n" in self.buffer:
                line, self.buffer = self.buffer.split(b"\n", 1)
                obj = json.loads(line)
                if predicate(obj):
                    return obj
                continue
            ready, _, _ = select.select([self.worker.stdout], [], [], max(0, end-time.monotonic()))
            if ready:
                chunk = os.read(self.worker.stdout.fileno(), 65536)
                if not chunk:
                    code = self.worker.poll()
                    # Never block reading stderr while the receiver is still running.
                    self.fail(f"worker stdout closed (exit={code})")
                self.buffer += chunk
        self.fail("packet timeout")

    def notify(self, conn, replaces=0, title="Synthetic", body="<b>fixture</b>", actions=("open", "Open"), timeout=0):
        return call(conn, BUS, OBJECT, BUS, "Notify", "(susssasa{sv}i)",
                    ("Example", replaces, "", title, body, actions, {"desktop-entry": GLib.Variant("s", "org.example.App")}, timeout), "(u)")[0]

    def test_single_owner_refuses_competitor(self):
        self.assertEqual(bus(self.a, "RequestName", "(su)", (BUS, 4), "(u)"), 1)
        self.launch()
        self.assertEqual(self.worker.wait(timeout=5), 1)
        self.assertEqual(bus(self.a, "GetNameOwner", "(s)", (BUS,), "(s)"), self.a.get_unique_name())
        bus(self.a, "ReleaseName", "(s)", (BUS,), "(u)")
        self.assertFalse(bus(self.b, "NameHasOwner", "(s)", (BUS,), "(b)"))
        self.assertIsNotNone(self.worker.poll())

    def test_request_name_race_never_queues(self):
        # A real private-bus competitor wins after NameHasOwner=false but
        # immediately before the receiver's atomic RequestName.
        sys.path.insert(0, str(ROOT / "services"))
        import independent_notification_server as server
        receiver = server.Receiver(42)
        self.addCleanup(receiver.cleanup)
        original = receiver.bus
        observed = []

        def race(method, signature, args, result):
            if method == "RequestName":
                observed.append(args)
                self.assertEqual(bus(self.a, "RequestName", "(su)", (BUS, 4), "(u)"), 1)
            return original(method, signature, args, result)

        receiver.bus = race
        with patch.dict(os.environ, {"TIDE_INDEPENDENT_NOTIFICATIONS": "1"}), patch.object(
                server, "disabled_native", return_value=True):
            self.assertFalse(receiver.start())
        self.assertEqual(observed, [(BUS, 4)])
        self.assertFalse(receiver.owns)
        self.assertEqual(bus(self.b, "GetNameOwner", "(s)", (BUS,), "(s)"), self.a.get_unique_name())
        self.assertEqual(bus(self.a, "ReleaseName", "(s)", (BUS,), "(u)"), 1)
        self.assertFalse(bus(self.b, "NameHasOwner", "(s)", (BUS,), "(b)"))
        # Keep the failed receiver connection alive until cleanup: no queued owner.

    def test_native_enabled_refused(self):
        self.enabled.write_text("true")
        self.launch()
        self.assertEqual(self.worker.wait(timeout=5), 1)
        self.assertFalse(bus(self.a, "NameHasOwner", "(s)", (BUS,), "(b)"))

    def test_short_lived_sender_retains_preview_and_disables_actions(self):
        self.launch()
        self.packet(lambda p: p.get("type") == "status" and p.get("safeToShow"))
        self.command(op="preview", enabled=True, previewEpoch=1)
        time.sleep(.2)
        sender = connection()
        first = self.notify(sender, title="Short-lived", timeout=1800)
        self.packet(lambda p: p.get("type") == "preview" and p.get("id") == first)
        sender.close_sync(None)
        self.packet(lambda p: p.get("type") == "historyChanged")
        time.sleep(.15)
        self.command(op="history", historyEpoch=1)
        # History must still be active and lose actions on sender disconnect;
        # old behavior would close both active preview and history row.
        history = self.packet(lambda p: p.get("type") == "history")
        record = next(r for r in history["entries"] if r["id"] == first)
        self.assertTrue(record["active"])
        self.assertEqual(record["actions"], [])
        self.assertEqual(record["revision"], 2)
        self.command(op="invoke", id=first, revision=1, key="open")
        self.command(op="invoke", id=first, revision=2, key="open")
        with self.assertRaises(GLib.Error):
            call(self.b, BUS, OBJECT, BUS, "CloseNotification", "(u)", (first,), "()")
        self.command(op="history", historyEpoch=2)
        history = self.packet(lambda p: p.get("type") == "history")
        self.assertTrue(next(r for r in history["entries"] if r["id"] == first)["active"])
        # The real close packet comes from the original expiry, not disconnect.
        closed = self.packet(lambda p: p.get("type") == "close" and p.get("id") == first, timeout=4)
        self.assertEqual(closed["id"], first)
        second = self.notify(self.b, replaces=first, title="Other sender")
        self.assertNotEqual(second, first)

    def test_owned_sender_and_parent_release(self):
        self.launch()
        ready = self.packet(lambda p: p.get("type") == "status" and p.get("safeToShow"))
        self.assertTrue(ready["available"])
        owner = bus(self.a, "GetNameOwner", "(s)", (BUS,), "(s)")
        self.assertEqual(bus(self.a, "GetConnectionUnixProcessID", "(s)", (owner,), "(u)"), self.worker.pid)
        self.command(op="preview", enabled=True, previewEpoch=1)
        # Give private pipe command a scheduling turn before D-Bus sends.
        time.sleep(.2)
        first = self.notify(self.a)
        packet = self.packet(lambda p: p.get("type") == "preview" and p.get("id") == first)
        self.assertEqual(packet["body"], "fixture")
        self.assertEqual(packet["previewEpoch"], 1)
        second = self.notify(self.b, first, "Other fixture")
        self.assertNotEqual(first, second)
        with self.assertRaises(GLib.Error):
            call(self.b, BUS, OBJECT, BUS, "CloseNotification", "(u)", (first,), "()")
        signals_a, signals_b = [], []
        def signal_handler(_conn, _sender, _path, _iface, name, params, target):
            target.append((name, params.unpack()))
        for conn, lst in [(self.a, signals_a), (self.b, signals_b)]:
            conn.signal_subscribe(None, BUS, None, OBJECT, None, Gio.DBusSignalFlags.NONE, signal_handler, lst)
        self.command(op="invoke", id=first, revision=1, key="open")
        until = time.monotonic() + 3
        while time.monotonic() < until and len(signals_a) < 2:
            GLib.MainContext.default().iteration(False)
            time.sleep(.02)
        self.assertIn(("ActionInvoked", (first, "open")), signals_a)
        self.assertIn(("NotificationClosed", (first, 2)), signals_a)
        self.assertEqual(signals_b, [])
        self.command(op="history", historyEpoch=1)
        history = self.packet(lambda p: p.get("type") == "history")
        self.assertEqual(history["historyEpoch"], 1)
        self.assertEqual(len(history["entries"]), 2)
        self.command(op="dnd", enabled=True, dndEpoch=1)
        ack = self.packet(lambda p: p.get("type") == "status" and p.get("dndEpoch") == 1)
        self.assertTrue(ack["dnd"])
        self.assertFalse(ack["safeToShow"])
        self.command(op="history", historyEpoch=2, dndEpoch=1)
        self.assertEqual(self.packet(lambda p: p.get("type") == "history")["entries"], [])
        self.command(op="dnd", enabled=False, dndEpoch=2)
        ack = self.packet(lambda p: p.get("type") == "status" and p.get("dndEpoch") == 2)
        self.assertTrue(ack["safeToShow"])
        self.command(op="history", historyEpoch=3, dndEpoch=1)  # stale command
        self.command(op="history", historyEpoch=4, dndEpoch=2)
        fresh = self.packet(lambda p: p.get("type") == "history")
        self.assertEqual(fresh["historyEpoch"], 4)
        self.assertEqual(fresh["dndEpoch"], 2)
        self.lock.write_text("true")
        self.packet(lambda p: p.get("type") == "status" and not p.get("safeToShow"))
        self.command(op="history", historyEpoch=5, dndEpoch=2)
        self.assertEqual(self.packet(lambda p: p.get("type") == "history")["entries"], [])
        self.worker.stdin.close()
        self.worker.wait(timeout=5)
        self.worker.stdin = None
        self.assertFalse(bus(self.a, "NameHasOwner", "(s)", (BUS,), "(b)"))


if __name__ == "__main__":
    unittest.main(verbosity=2)
