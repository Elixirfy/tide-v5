#!/usr/bin/env python3
"""Opt-in Tide FDO receiver. Only private child pipes carry sanitized content."""
import ctypes
import json
import os
import re
import signal
import sys
import time
import tomllib

from gi.repository import Gio, GLib
from notification_probe import call_noctalia, installed_icon_file
from independent_notification_core import Store, OWNER, MAX_ACTIONS

BUS = "org.freedesktop.Notifications"
OBJECT = "/org/freedesktop/Notifications"
DBUS = "org.freedesktop.DBus"
DBUS_OBJECT = "/org/freedesktop/DBus"
MAX_COMMAND = 4096
MAX_INPUT = 1_048_576
MAX_INPUT_WITH_IMAGE = 8 * MAX_INPUT
MAX_OUTPUT = 262144


class NotifyFailure(ValueError):
    """Fixed aggregate reason; never expose exception labels or request data."""
    def __init__(self, counter):
        self.counter = counter
        super().__init__("Notification request rejected")

XML = """<node><interface name="org.freedesktop.Notifications">
<method name="GetCapabilities"><arg type="as" direction="out"/></method>
<method name="Notify"><arg type="s" direction="in"/><arg type="u" direction="in"/>
<arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/>
<arg type="as" direction="in"/><arg type="a{sv}" direction="in"/><arg type="i" direction="in"/>
<arg type="u" direction="out"/></method>
<method name="CloseNotification"><arg type="u" direction="in"/></method>
<method name="GetServerInformation"><arg type="s" direction="out"/><arg type="s" direction="out"/>
<arg type="s" direction="out"/><arg type="s" direction="out"/></method>
<signal name="NotificationClosed"><arg type="u"/><arg type="u"/></signal>
<signal name="ActionInvoked"><arg type="u"/><arg type="s"/></signal>
</interface></node>"""


def disabled_native():
    if call_noctalia("config-get", "notification.enable_daemon") != "false":
        return False
    try:
        config = tomllib.loads(call_noctalia("config-get", "notification"))
        settings = config.get("notification", config)
        return (isinstance(settings, dict) and settings.get("enable_daemon") is False
                and settings.get("filter", {}) == {} and settings.get("filter_order", []) == []
                and settings.get("blacklist", []) == [] and settings.get("monitors") == []
                and settings.get("follow_focused_output") is False)
    except (AttributeError, TypeError, ValueError):
        return False


def unlocked_native():
    try:
        status = json.loads(call_noctalia("status"))
        return isinstance(status, dict) and status.get("locked") is False
    except (ValueError, TypeError):
        return False


def bounded_input(params):
    """Permit one ignored portal image-data array; keep the non-image bound."""
    size = params.get_size()
    if size <= MAX_INPUT:
        return True
    if size > MAX_INPUT_WITH_IMAGE:
        return False
    hints = params.get_child_value(6)
    # Inspect only small dictionary keys and the typed image tuple metadata.
    # Never unpack, copy, resolve or decode the ignored image byte array.
    if hints.n_children() > 64:
        return False
    ignored = None
    for i in range(hints.n_children()):
        entry = hints.get_child_value(i)
        key = entry.get_child_value(0)
        if key.get_size() > 128:
            return False
        if key.get_string() != "image-data":
            continue
        if ignored is not None:
            return False
        value = entry.get_child_value(1).get_variant()
        if value.get_type_string() != "(iiibiiay)":
            return False
        width, height, stride = (value.get_child_value(i).get_int32() for i in range(3))
        alpha = value.get_child_value(3).get_boolean()
        bits, channels = (value.get_child_value(i).get_int32() for i in (4, 5))
        ignored = value.get_child_value(6).get_size()
        if (width <= 0 or height <= 0 or bits != 8 or channels != (4 if alpha else 3)
                or not width * channels <= stride <= MAX_INPUT_WITH_IMAGE
                or ignored not in ((height - 1) * stride + width * channels, height * stride)):
            return False
    return ignored is not None and size - ignored <= MAX_INPUT


def hint(hints, key, kind, default):
    value = hints.lookup_value(key, GLib.VariantType.new(kind))
    return default if value is None else value.unpack()


class Receiver:
    def __init__(self, generation):
        self.generation = generation
        self.sequence = 0
        self.loop = GLib.MainLoop()
        self.store = Store(self.event)
        self.connection = None
        self.registration = 0
        self.subscription = 0
        self.owns = False
        self.available = False
        self.unlocked = False
        self.dnd = False
        self.dnd_epoch = 0
        self.preview_enabled = False
        self.preview_epoch = 0
        self.history_epoch = 0
        self.history_revision_seen = 0
        self.history_change_source = 0
        self.active_preview = 0
        self.input = bytearray()
        self.discard_input = False
        self.last_native = 0.0
        self.last_lock = 0.0
        self.output = bytearray()
        self.output_watch = 0
        self.output_since = 0.0
        self.stopping = False
        self.exit_code = 1
        self.counts = dict(notifyAccepted=0, notifyRejected=0, previewEligible=0, previewEmitted=0,
                           rejectedSize=0, rejectedUnavailable=0, rejectedInvalid=0, rejectedInternal=0)

    @property
    def safe(self):
        return self.available and self.unlocked and not self.dnd

    def bump(self, counter):
        self.counts[counter] = min(self.counts[counter] + 1, (1 << 53) - 1)

    def send(self, type_, **payload):
        if self.stopping:
            return False
        self.sequence += 1
        packet = (json.dumps(dict(generation=self.generation, sequence=self.sequence, dndEpoch=self.dnd_epoch, type=type_, **payload),
                             ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
        if len(self.output) + len(packet) > MAX_OUTPUT:
            self.stop()
            return False
        if not self.output:
            self.output_since = time.monotonic()
        self.output.extend(packet)
        if not self.output_watch:
            self.output_watch = GLib.io_add_watch(sys.stdout.fileno(), GLib.PRIORITY_DEFAULT,
                GLib.IO_OUT | GLib.IO_HUP | GLib.IO_ERR, self.flush_output)
        return True

    def flush_output(self, _source, condition):
        if condition & (GLib.IO_ERR | GLib.IO_HUP):
            return self.stop()
        try:
            written = os.write(sys.stdout.fileno(), self.output)
            del self.output[:written]
        except BlockingIOError:
            return True
        except OSError:
            return self.stop()
        if not self.output:
            self.output_watch = 0
            return False
        return True

    def status(self):
        self.send("status", available=self.available, safeToShow=self.safe, dnd=self.dnd, counts=dict(self.counts))

    def discard_history_change(self):
        if self.history_change_source:
            GLib.source_remove(self.history_change_source)
            self.history_change_source = 0
        self.history_revision_seen = self.store.history_revision

    def queue_history_change(self):
        if self.store.history_revision == self.history_revision_seen:
            return
        if not self.safe or self.stopping:
            self.discard_history_change()
        elif not self.history_change_source:
            self.history_change_source = GLib.timeout_add(50, self.flush_history_change)

    def flush_history_change(self):
        self.history_change_source = 0
        changed = self.store.history_revision != self.history_revision_seen
        self.history_revision_seen = self.store.history_revision
        if changed and self.safe and not self.stopping:
            self.send("historyChanged")
        return False

    def clear_preview(self):
        if self.active_preview:
            self.send("close", id=self.active_preview)
            self.active_preview = 0

    def event(self, kind, record, value):
        if self.owns and not self.stopping and record.sender_alive:
            try:
                if kind == "closed":
                    self.connection.emit_signal(record.sender, OBJECT, BUS, "NotificationClosed",
                                                GLib.Variant("(uu)", (record.ident, value)))
                elif kind == "action":
                    self.connection.emit_signal(record.sender, OBJECT, BUS, "ActionInvoked",
                                                GLib.Variant("(us)", (record.ident, value)))
            except GLib.Error:
                pass
        if kind == "closed":
            if record.ident == self.active_preview:
                self.clear_preview()
            self.queue_history_change()

    def bus(self, method, signature, args, result):
        reply = self.connection.call_sync(DBUS, DBUS_OBJECT, DBUS, method,
                                          GLib.Variant(signature, args), GLib.VariantType.new(result),
                                          Gio.DBusCallFlags.NO_AUTO_START, 1000, None)
        return reply.unpack()[0]

    def start(self):
        if os.environ.get("TIDE_INDEPENDENT_NOTIFICATIONS") != "1" or not disabled_native():
            return False
        self.connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        self.connection.set_exit_on_close(False)
        self.connection.connect("closed", lambda *_: self.stop())
        if self.bus("NameHasOwner", "(s)", (BUS,), "(b)") is not False:
            return False
        info = Gio.DBusNodeInfo.new_for_xml(XML)
        self.registration = self.connection.register_object(OBJECT, info.interfaces[0], self.method, None, None)
        if not self.registration:
            return False
        self.subscription = self.connection.signal_subscribe(
            DBUS, DBUS, "NameOwnerChanged", DBUS_OBJECT, None,
            Gio.DBusSignalFlags.NONE, self.owner_changed)
        if self.bus("RequestName", "(su)", (BUS, 4), "(u)") != 1:
            return False
        self.owns = True
        if self.bus("GetNameOwner", "(s)", (BUS,), "(s)") != self.connection.get_unique_name():
            return False
        self.available = True
        self.unlocked = unlocked_native()
        self.last_lock = time.monotonic()
        self.last_native = time.monotonic()
        os.set_blocking(sys.stdin.fileno(), False)
        os.set_blocking(sys.stdout.fileno(), False)
        GLib.io_add_watch(sys.stdin.fileno(), GLib.PRIORITY_DEFAULT,
                          GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.read_input)
        GLib.timeout_add(1000, self.tick)
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self.stop)
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self.stop)
        self.status()
        return True

    def stop(self, *_):
        self.stopping = True
        self.discard_history_change()
        self.loop.quit()
        return False

    def cleanup(self):
        if self.connection is None:
            return
        try:
            if self.owns:
                self.bus("ReleaseName", "(s)", (BUS,), "(u)")
            if self.subscription:
                self.connection.signal_unsubscribe(self.subscription)
            if self.registration:
                self.connection.unregister_object(self.registration)
        except GLib.Error:
            pass
        self.owns = False
        self.store.active.clear()
        self.store.history.clear()

    def owner_changed(self, _conn, _sender, _path, _iface, _signal, parameters):
        name, old, new = parameters.unpack()
        if name == BUS and self.owns and new != self.connection.get_unique_name():
            self.stop()
        elif not new and OWNER.fullmatch(name):
            self.store.disconnect(name)
            self.queue_history_change()

    def tick(self):
        if self.stopping:
            return False
        if self.output and time.monotonic() - self.output_since > 3:
            return self.stop()
        self.store.expire()
        # One fresh native lock sample per second; no content reads.
        self.refresh_lock()
        if not self.safe:
            self.clear_preview()
        if time.monotonic() - self.last_native >= 5:
            self.last_native = time.monotonic()
            try:
                if (not disabled_native() or
                        self.bus("GetNameOwner", "(s)", (BUS,), "(s)") != self.connection.get_unique_name()):
                    self.stop()
                    return False
            except GLib.Error:
                self.stop()
                return False
        self.status()
        return True

    def refresh_lock(self):
        was_safe = self.safe
        self.unlocked = unlocked_native()
        self.last_lock = time.monotonic()
        if not self.safe:
            self.clear_preview()
            self.discard_history_change()
        if self.safe != was_safe:
            self.status()

    def notify(self, sender, params):
        # Do not unpack image or arbitrary hint variants.
        if not bounded_input(params):
            raise NotifyFailure("rejectedSize")
        get = params.get_child_value
        actions_variant = get(5)
        pairs = []
        if actions_variant.n_children() % 2 == 0:
            for i in range(0, min(actions_variant.n_children(), MAX_ACTIONS * 2), 2):
                pairs.append((actions_variant.get_child_value(i).get_string(),
                              actions_variant.get_child_value(i + 1).get_string()))
        hints = get(6)
        urgency = hint(hints, "urgency", "y", 1)
        if urgency not in (0, 1, 2):
            urgency = 1
        ident, changed = self.store.notify(
            sender, get(1).get_uint32(), get(0).get_string(), get(3).get_string(),
            get(4).get_string(), hint(hints, "desktop-entry", "s", ""),
            hint(hints, "category", "s", ""), pairs, urgency,
            hint(hints, "transient", "b", False), hint(hints, "resident", "b", False),
            get(7).get_int32())
        self.bump("notifyAccepted")
        if changed and self.active_preview == ident:
            self.clear_preview()
        if changed and self.preview_enabled and time.monotonic() - self.last_lock > .25:
            self.refresh_lock()
        if changed and self.safe and self.preview_enabled:
            record = self.store.active.get(ident)
            if record and not record.sensitive:
                self.bump("previewEligible")
                self.clear_preview()
                self.active_preview = ident
                payload = record.public(icon=installed_icon_file(record.desktop))
                payload.pop("actions")
                payload.pop("active")
                if self.send("preview", previewEpoch=self.preview_epoch, **payload):
                    self.bump("previewEmitted")
        self.queue_history_change()
        return ident

    def method(self, _conn, sender, _path, _iface, method, params, invocation):
        try:
            if not self.owns or self.stopping or not OWNER.fullmatch(sender):
                raise NotifyFailure("rejectedUnavailable")
            if method == "GetServerInformation":
                reply = GLib.Variant("(ssss)", ("Tide Island", "Tide", "1", "1.2"))
            elif method == "GetCapabilities":
                reply = GLib.Variant("(as)", (["body", "actions"],))
            elif method == "Notify":
                reply = GLib.Variant("(u)", (self.notify(sender, params),))
            elif method == "CloseNotification":
                ident = params.get_child_value(0).get_uint32()
                if not self.store.close(ident, 3, sender):
                    raise ValueError("Unknown notification")
                reply = GLib.Variant("()", ())
            else:
                raise ValueError("Unknown method")
            invocation.return_value(reply)
        except (ValueError, TypeError, GLib.Error) as error:
            if method == "Notify":
                self.bump("notifyRejected")
                self.bump(error.counter if isinstance(error, NotifyFailure) else "rejectedInvalid")
            invocation.return_dbus_error("org.freedesktop.Notifications.Error.Failed", "Notification request rejected")
        except Exception:
            if method == "Notify":
                self.bump("notifyRejected")
                self.bump("rejectedInternal")
            invocation.return_dbus_error("org.freedesktop.Notifications.Error.Failed", "Notification request failed")

    def handle_command(self, raw):
        try:
            cmd = json.loads(raw)
        except (ValueError, UnicodeError, RecursionError):
            return
        if not isinstance(cmd, dict) or type(cmd.get("generation")) is not int or cmd["generation"] != self.generation:
            return
        op = cmd.get("op")
        if op != "dnd" and (type(cmd.get("dndEpoch")) is not int or cmd["dndEpoch"] != self.dnd_epoch):
            return
        enabled = cmd.get("enabled")
        epoch = cmd.get("previewEpoch")
        if (op == "preview" and type(enabled) is bool and type(epoch) is int
                and self.preview_epoch < epoch <= 2_147_483_647):
            self.preview_epoch = epoch
            self.clear_preview()
            self.preview_enabled = enabled
            if not enabled:
                self.clear_preview()
        elif op == "dnd" and type(enabled) is bool:
            dnd_epoch = cmd.get("dndEpoch")
            if type(dnd_epoch) is not int or not self.dnd_epoch < dnd_epoch <= 2_147_483_647:
                return
            self.dnd_epoch = dnd_epoch
            self.dnd = enabled
            self.clear_preview()
            self.discard_history_change()
            self.status()
        elif op == "history":
            epoch = cmd.get("historyEpoch")
            if type(epoch) is not int or not self.history_epoch < epoch <= 2_147_483_647:
                return
            self.history_epoch = epoch
            self.refresh_lock()
            if not self.safe:
                self.clear_preview()
            self.status()
            entries = self.store.history_entries() if self.safe else []
            self.discard_history_change()
            # Bound encoded history below the QML line-parser limit; newest rows win.
            while entries and len(json.dumps(entries, ensure_ascii=False).encode("utf-8")) > 60_000:
                entries.pop()
            self.send("history", historyEpoch=self.history_epoch, entries=entries)
        elif op in ("dismiss", "invoke", "clear"):
            self.refresh_lock()
            if not self.safe:
                self.clear_preview()
                self.status()
                return
            ident, revision = cmd.get("id"), cmd.get("revision")
            if op == "clear":
                self.store.clear_history()
                self.queue_history_change()
            elif type(ident) is int and type(revision) is int:
                if op == "dismiss":
                    self.store.user_dismiss(ident, revision)
                elif isinstance(cmd.get("key"), str):
                    self.store.user_invoke(ident, revision, cmd["key"])

    def read_input(self, _source, condition):
        if condition & GLib.IO_ERR:
            return self.stop()
        try:
            chunk = os.read(sys.stdin.fileno(), MAX_COMMAND)
        except BlockingIOError:
            return True
        except OSError:
            return self.stop()
        if not chunk:
            return self.stop()
        for byte in chunk:
            if byte == 10:
                if not self.discard_input:
                    self.handle_command(bytes(self.input))
                self.input.clear()
                self.discard_input = False
            elif not self.discard_input:
                if len(self.input) == MAX_COMMAND:
                    self.input.clear()
                    self.discard_input = True
                else:
                    self.input.append(byte)
        return True


def main():
    if len(sys.argv) != 2 or not re.fullmatch(r"[1-9][0-9]{0,9}", sys.argv[1]):
        return 1
    parent = os.getppid()
    if parent <= 1:
        return 1
    if ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != parent:
        return 1
    receiver = Receiver(int(sys.argv[1]))
    try:
        if not receiver.start():
            return 1
        receiver.loop.run()
    except Exception:
        return 1
    finally:
        receiver.cleanup()
    return receiver.exit_code


if __name__ == "__main__":
    sys.exit(main())
