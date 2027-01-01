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
        self.r.send = lambda type_, **payload: self.packets.append(dict(type=type_, dndEpoch=self.r.dnd_epoch, **payload)) or True
        self.addCleanup(self.r.discard_history_change)
        self.r.available = self.r.unlocked = True
        self.r.last_lock = time.monotonic()
        self.locked = False
        self.original_lock = server.unlocked_native
        server.unlocked_native = lambda: not self.locked
        self.addCleanup(setattr, server, "unlocked_native", self.original_lock)

    def command(self, **msg):
        self.r.handle_command(json.dumps(dict(generation=42, dndEpoch=self.r.dnd_epoch) | msg).encode())

    def notify(self, sender=":1.22", replaces=0, title="Synthetic", hints=None):
        if hints is None:
            hints = {"desktop-entry": GLib.Variant("s", "org.example.App"),
                     "image-data": GLib.Variant("ay", [0, 1, 2]),
                     "urgency": GLib.Variant("y", 2)}
        variant = GLib.Variant("(susssasa{sv}i)", (
            "Example", replaces, "/secret/image.png", title, "<b>body</b>",
            ["open", "Open", "inline-reply", "Reply"], hints, -1))
        return self.r.notify(sender, variant)

    def test_aggregate_diagnostics_only_counts(self):
        self.notify(title="Preview disabled")
        self.command(op="preview", enabled=True, previewEpoch=1)
        self.notify(title="Normal")
        self.notify(title="Verification code 123456")
        self.command(op="dnd", enabled=True, dndEpoch=1)
        self.notify(title="Suppressed")
        self.r.status()
        counts = self.packets[-1]["counts"]
        self.assertEqual(counts, dict(notifyAccepted=4, notifyRejected=0, previewEligible=1, previewEmitted=1,
                                      rejectedSize=0,rejectedUnavailable=0,rejectedInvalid=0,rejectedInternal=0))
        # Invalid method caller only increments the aggregate rejection, no content.
        errors=[]
        class Invocation:
            def return_dbus_error(self, *args): errors.append(args)
        self.r.method(None,":1.5",None,None,"Notify",None,Invocation())
        self.r.status()
        self.assertEqual(self.packets[-1]["counts"]["notifyRejected"],1)
        self.assertEqual(self.packets[-1]["counts"]["rejectedUnavailable"],1)
        self.assertTrue(errors)
        self.assertTrue(all(type(v) is int for v in self.packets[-1]["counts"].values()))
        self.assertNotIn("Suppressed",json.dumps(self.packets[-1]))

    def test_portal_shaped_notification_identity_and_size(self):
        self.command(op="preview", enabled=True, previewEpoch=1)
        def portal(desktop, icon=b""):
            hints={"desktop-entry": GLib.Variant("s",desktop), "image-data": GLib.Variant("ay",icon)}
            return GLib.Variant("(susssasa{sv}i)",("",0,"","Synthetic portal title","Synthetic body",[],hints,-1))
        self.r.notify(":1.33",portal("firefox"))
        self.assertEqual(self.packets[-1]["type"],"preview")
        self.assertEqual(self.packets[-1]["app"],"")
        self.assertEqual(self.packets[-1]["desktopEntry"],"firefox")
        self.r.notify(":1.34",portal(""))
        self.assertEqual(self.r.counts["notifyAccepted"],2)
        self.assertEqual(self.r.counts["previewEligible"],1)
        errors=[]
        class Invocation:
            def return_dbus_error(self,*args): errors.append(args)
        self.r.owns=True
        self.r.method(None,":1.35",None,None,"Notify",portal("firefox",bytes(server.MAX_INPUT)),Invocation())
        self.assertTrue(errors)
        self.assertEqual(self.r.counts["notifyRejected"],1)
        self.assertEqual(self.r.counts["rejectedSize"],1)
        self.assertEqual(self.r.counts["notifyAccepted"],2)
        self.r.owns=False

    def test_bounded_ignored_portal_image_data(self):
        # Actual GVariant structure as GTK portal emits; create serialized
        # bytes directly to avoid expanding an image into Python integers.
        def image(size, width=512, height=512, stride=2048, alpha=True, bits=8, channels=4):
            data=GLib.Variant.new_from_bytes(GLib.VariantType.new("ay"),GLib.Bytes.new(bytes(size)),True)
            return GLib.Variant.new_tuple(GLib.Variant("i",width),GLib.Variant("i",height),
                GLib.Variant("i",stride),GLib.Variant("b",alpha),
                GLib.Variant("i",bits),GLib.Variant("i",channels),data)
        def request(hints, title="Synthetic portal title"):
            return GLib.Variant("(susssasa{sv}i)",("",0,"",title,"Synthetic body",[],hints,-1))
        valid=request({"desktop-entry":GLib.Variant("s","firefox"),"image-data":image(server.MAX_INPUT)})
        self.assertGreater(valid.get_size(),server.MAX_INPUT)
        self.assertTrue(server.bounded_input(valid))
        large=request({"desktop-entry":GLib.Variant("s","firefox"),"image-data":image(4*server.MAX_INPUT,1024,1024,4096)})
        self.assertTrue(server.bounded_input(large))
        for malformed in (
            image(server.MAX_INPUT, width=-1), image(server.MAX_INPUT, height=0),
            image(server.MAX_INPUT, stride=1), image(server.MAX_INPUT, bits=16),
            image(server.MAX_INPUT, alpha=False), image(server.MAX_INPUT, channels=3),
            image(server.MAX_INPUT, height=511), image(server.MAX_INPUT+1)):
            self.assertFalse(server.bounded_input(request({"image-data":malformed})))
        self.command(op="preview",enabled=True,previewEpoch=1)
        self.r.notify(":1.40",valid)
        self.assertEqual(self.r.counts["previewEmitted"],1)
        self.assertNotIn("image-data",self.packets[-1])
        self.r.notify(":1.41",large)
        self.assertEqual(self.r.counts["previewEmitted"],2)
        self.assertNotIn("image-data",self.packets[-1])
        self.assertFalse(server.bounded_input(request({"unknown-large":image(server.MAX_INPUT)})))
        self.assertFalse(server.bounded_input(request({"image-data":image(server.MAX_INPUT_WITH_IMAGE)})))
        self.assertFalse(server.bounded_input(request({"image-data":image(server.MAX_INPUT)}, "A"*server.MAX_INPUT)))
        extra={str(i):GLib.Variant("b",True) for i in range(65)}
        extra["image-data"]=image(server.MAX_INPUT)
        self.assertFalse(server.bounded_input(request(extra)))
        self.assertFalse(server.bounded_input(request({"image-data":image(server.MAX_INPUT),
            "unknown-large":image(server.MAX_INPUT)})))
        duplicate=GLib.Variant.new_array(GLib.VariantType.new("{sv}"),[
            GLib.Variant.new_dict_entry(GLib.Variant("s","image-data"),GLib.Variant.new_variant(image(server.MAX_INPUT))),
            GLib.Variant.new_dict_entry(GLib.Variant("s","image-data"),GLib.Variant.new_variant(image(server.MAX_INPUT)))])
        parts=[valid.get_child_value(i) for i in range(8)]
        parts[6]=duplicate
        self.assertFalse(server.bounded_input(GLib.Variant.new_tuple(*parts)))
        rejected=request({"image-data":image(server.MAX_INPUT, width=-1)})
        errors=[]
        class Invocation:
            def return_dbus_error(self,*args): errors.append(args)
        self.r.owns=True
        before=len(self.r.store.active)
        for _ in range(8):
            self.r.method(None,":1.42",None,None,"Notify",rejected,Invocation())
        self.r.owns=False
        self.assertEqual(len(errors),8)
        self.assertEqual(self.r.counts["rejectedSize"],8)
        self.assertEqual(len(self.r.store.active),before)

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
        self.assertEqual(self.packets[-1], dict(type="close", dndEpoch=0, id=second))
        self.command(op="preview", enabled=True, previewEpoch=3)
        self.command(op="preview", enabled=False, previewEpoch=2)  # stale toggle
        third = self.notify(title="Third")
        self.assertEqual(self.packets[-1]["id"], third)
        self.assertEqual(self.packets[-1]["previewEpoch"], 3)
        self.assertNotEqual(first, third)

    def test_independent_dnd_lock_and_history_epoch(self):
        self.command(op="preview", enabled=True, previewEpoch=1)
        first = self.notify()
        self.command(op="dnd", enabled=True, dndEpoch=1)
        self.assertFalse(self.packets[-1]["safeToShow"])
        self.notify(title="During DND")
        self.command(op="history", historyEpoch=1)
        self.assertEqual(self.packets[-1]["entries"], [])
        self.command(op="dnd", enabled=False, dndEpoch=2)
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

    def flush_history_pulse(self):
        deadline = time.monotonic() + 1
        while self.r.history_change_source and time.monotonic() < deadline:
            GLib.MainContext.default().iteration(False)
            time.sleep(.005)
        self.assertFalse(self.r.history_change_source)

    def test_history_pulse_preview_off_close_expiry_and_coalescing(self):
        first = self.notify()
        second = self.notify(title="Second")
        self.flush_history_pulse()
        self.assertEqual(self.packets, [dict(type="historyChanged", dndEpoch=0)])
        self.command(op="history", historyEpoch=1)
        self.assertEqual(len(self.packets[-1]["entries"]), 2)
        n = len(self.packets)
        self.notify(title="Second")  # implicit duplicate
        self.flush_history_pulse()
        self.assertEqual(len(self.packets), n)
        self.r.store.close(first, 3, ":1.22")
        self.r.store.active[second].expiry = time.monotonic() - 1
        self.r.store.expire()
        self.flush_history_pulse()
        self.assertEqual(self.packets[-1], dict(type="historyChanged", dndEpoch=0))
        self.command(op="history", historyEpoch=2)
        self.assertTrue(all(not entry["active"] for entry in self.packets[-1]["entries"]))
        self.command(op="clear")
        self.flush_history_pulse()
        self.assertEqual(self.packets[-1], dict(type="historyChanged", dndEpoch=0))

    def test_dnd_epoch_fences_commands_pulses_no_replay(self):
        self.notify()
        self.command(op="dnd", enabled=True, dndEpoch=1)
        self.assertTrue(self.r.dnd)
        self.assertEqual(self.packets[-1]["dndEpoch"], 1)
        self.notify(title="Hidden")
        self.flush_history_pulse()
        self.assertFalse(any(p["type"] == "historyChanged" for p in self.packets))
        self.command(op="dnd", enabled=False, dndEpoch=1)  # stale
        self.assertTrue(self.r.dnd)
        self.command(op="dnd", enabled=False, dndEpoch=2)
        self.assertFalse(self.r.dnd)
        self.assertEqual(self.packets[-1]["dndEpoch"], 2)
        n = len(self.packets)
        self.command(op="history", historyEpoch=1, dndEpoch=1)
        self.command(op="dnd", enabled=True, dndEpoch=True)
        self.assertEqual(len(self.packets), n)
        self.flush_history_pulse()
        self.assertEqual(len(self.packets), n)
        self.command(op="history", historyEpoch=1)
        self.assertEqual(len(self.packets[-1]["entries"]), 2)
        self.locked = True
        self.r.refresh_lock()
        self.notify(title="Locked")
        self.flush_history_pulse()
        self.assertNotEqual(self.packets[-1]["type"], "historyChanged")

    def test_sensitive_replacement_removes_visible_history(self):
        ident = self.notify()
        self.flush_history_pulse()
        self.command(op="history", historyEpoch=1)
        self.assertEqual(len(self.packets[-1]["entries"]), 1)
        self.notify(replaces=ident, title="Verification code 123456")
        self.flush_history_pulse()
        self.assertEqual(self.packets[-1], dict(type="historyChanged", dndEpoch=0))
        self.command(op="history", historyEpoch=2)
        self.assertEqual(self.packets[-1]["entries"], [])

    def test_wire_pulse_has_only_protocol_fields(self):
        receiver = server.Receiver(9)
        receiver.output_watch = 1
        receiver.dnd_epoch = 3
        receiver.send("historyChanged")
        self.assertEqual(json.loads(receiver.output), dict(
            type="historyChanged", generation=9, sequence=1, dndEpoch=3))

    def test_stale_generation(self):
        self.r.handle_command(b'{"generation":41,"op":"preview","enabled":true,"previewEpoch":1}')
        self.assertFalse(self.r.preview_enabled)
        self.r.handle_command(b'{"generation":true,"op":"dnd","enabled":true}')
        self.assertFalse(self.r.dnd)


if __name__ == "__main__":
    unittest.main(verbosity=2)
