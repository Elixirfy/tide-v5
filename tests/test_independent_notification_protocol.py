#!/usr/bin/env python3
"""Actual GLib Variant decoding + private protocol, no bus or native IPC."""
import json
import sys
import time
from pathlib import Path
import unittest

from gi.repository import GLib
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "services"))
import independent_notification_server as server


class ProtocolTests(unittest.TestCase):
    def setUp(self):
        self.r = server.Receiver(42)
        self.packets = []
        self.r.send = lambda type_, **payload: self.packets.append(dict(type=type_, **payload))
        self.r.available = self.r.unlocked = True
        self.r.last_lock = time.monotonic()
        self.locked = False
        self.original_lock = server.unlocked_native
        server.unlocked_native = lambda: not self.locked
        self.addCleanup(setattr, server, "unlocked_native", self.original_lock)

    def command(self, **msg):
        self.r.handle_command(json.dumps(dict(generation=42, **msg)).encode())

    def notify(self, sender=":1.22", replaces=0, title="Synthetic", hints=None):
        if hints is None:
            hints = {"desktop-entry": GLib.Variant("s", "org.example.App"),
                     "image-data": GLib.Variant("ay", [0, 1, 2]),
                     "urgency": GLib.Variant("y", 2)}
        variant = GLib.Variant("(susssasa{sv}i)", (
            "Example", replaces, "/secret/image.png", title, "<b>body</b>",
            ["open", "Open", "inline-reply", "Reply"], hints, -1))
        return self.r.notify(sender, variant)

    def test_default_off_epoch_and_no_replay(self):
        first = self.notify()
        self.assertEqual(self.packets, [])
        self.command(op="preview", enabled=True, previewEpoch=1)
        self.assertEqual(self.packets, [])
        second = self.notify(title="New")
        preview = self.packets[-1]
        self.assertEqual(preview["type"], "preview")
        self.assertEqual(preview["id"], second)
        self.assertEqual(preview["previewEpoch"], 1)
        self.assertEqual(preview["body"], "body")
        self.assertNotIn("/secret", json.dumps(preview))
        self.command(op="preview", enabled=False, previewEpoch=2)
        self.assertEqual(self.packets[-1], dict(type="close", id=second))
        self.command(op="preview", enabled=True, previewEpoch=3)
        self.command(op="preview", enabled=False, previewEpoch=2)  # stale toggle
        third = self.notify(title="Third")
        self.assertEqual(self.packets[-1]["id"], third)
        self.assertEqual(self.packets[-1]["previewEpoch"], 3)
        self.assertNotEqual(first, third)

    def test_independent_dnd_lock_and_history_epoch(self):
        self.command(op="preview", enabled=True, previewEpoch=1)
        first = self.notify()
        self.command(op="dnd", enabled=True)
        self.assertFalse(self.packets[-1]["safeToShow"])
        self.notify(title="During DND")
        self.command(op="history", historyEpoch=1)
        self.assertEqual(self.packets[-1]["entries"], [])
        self.command(op="dnd", enabled=False)
        self.command(op="history", historyEpoch=2)
        self.assertEqual(self.packets[-1]["historyEpoch"], 2)
        self.assertEqual(len(self.packets[-1]["entries"]), 2)
        n = len(self.packets)
        self.command(op="history", historyEpoch=1)
        self.assertEqual(len(self.packets), n)
        self.locked = True
        self.command(op="history", historyEpoch=3)
        self.assertEqual(self.packets[-1]["entries"], [])
        self.command(op="dismiss", id=first, revision=1)
        self.assertIn(first, self.r.store.active)

    def test_auth_and_invalid_variant_type(self):
        self.command(op="preview", enabled=True, previewEpoch=1)
        otp = self.notify(title="Verification code 123456", hints={"urgency": GLib.Variant("s", "critical")})
        self.assertTrue(self.r.store.active[otp].sensitive)
        self.assertEqual(self.r.store.active[otp].urgency, 1)
        self.assertEqual(self.packets, [])

    def test_action_revision(self):
        first = self.notify()
        self.notify(replaces=first, title="New content")
        self.command(op="invoke", id=first, revision=1, key="open")
        self.assertIn(first, self.r.store.active)
        self.command(op="invoke", id=first, revision=2, key="open")
        self.assertNotIn(first, self.r.store.active)

    def test_native_policy_gate(self):
        original = server.call_noctalia
        self.addCleanup(setattr, server, "call_noctalia", original)
        config = "enable_daemon=false\nmonitors=[]\nfollow_focused_output=false"
        def fake(*args):
            return "false" if args[-1] == "notification.enable_daemon" else config
        server.call_noctalia = fake
        self.assertTrue(server.disabled_native())
        config += "\n[filter.other]\nshow_toast=false"
        self.assertFalse(server.disabled_native())
        config = None
        self.assertFalse(server.disabled_native())

    def test_stale_generation(self):
        self.r.handle_command(b'{"generation":41,"op":"preview","enabled":true,"previewEpoch":1}')
        self.assertFalse(self.r.preview_enabled)
        self.r.handle_command(b'{"generation":true,"op":"dnd","enabled":true}')
        self.assertFalse(self.r.dnd)


if __name__ == "__main__":
    unittest.main(verbosity=2)
