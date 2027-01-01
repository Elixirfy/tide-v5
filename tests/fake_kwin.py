#!/usr/bin/env python3
"""Private-session fixture for the KineticWE/KWin VirtualDesktopManager API.

No production code imports this fixture. Run only under dbus-run-session, with
ISLAND_TEST_SESSION_BUS=1. It provides 3 desktops regardless of occupied windows
and allows external Set() to emulate keyboard switching.
"""
import os
import signal
import sys
from gi.repository import Gio, GLib

if os.environ.get("ISLAND_TEST_SESSION_BUS") != "1" or not os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
    raise SystemExit("Use a private dbus-run-session with ISLAND_TEST_SESSION_BUS=1")

BUS_NAME = "org.kde.KWin"
PATH = "/VirtualDesktopManager"
IFACE = "org.kde.KWin.VirtualDesktopManager"
TEST_IFACE = "local.DynamicIsland.Fixture"
XML = f"""<node>
<interface name="{IFACE}">
  <property name="desktops" type="a(uss)" access="read"/>
  <property name="current" type="s" access="readwrite"/>
  <signal name="currentChanged"><arg type="s"/></signal>
  <signal name="desktopCreated"><arg type="s"/></signal>
  <signal name="desktopRemoved"><arg type="s"/></signal>
  <signal name="desktopDataChanged"><arg type="s"/></signal>
  <signal name="countChanged"><arg type="u"/></signal>
</interface>
<interface name="{TEST_IFACE}">
  <method name="AddDesktop"><arg type="s" direction="in"/><arg type="s" direction="in"/></method>
  <method name="RemoveDesktop"><arg type="s" direction="in"/></method>
  <method name="RenameDesktop"><arg type="s" direction="in"/><arg type="s" direction="in"/></method>
</interface>
</node>"""

names = [("desk-1", "Desktop 1"), ("desk-2", "Desktop 2"), ("desk-3", "Desktop 3")]
current = "desk-1"
loop = GLib.MainLoop()

def emit(connection, event, variant):
    connection.emit_signal(None, PATH, IFACE, event, variant)

def get_property(connection, sender, path, iface, name):
    if name == "current":
        return GLib.Variant("s", current)
    if name == "desktops":
        return GLib.Variant("a(uss)", [(i, uuid, label) for i, (uuid, label) in enumerate(names)])
    return None

def set_property(connection, sender, path, iface, name, value):
    global current
    uuid = value.unpack()
    if name != "current" or not any(i[0] == uuid for i in names):
        return False
    current = uuid
    emit(connection, "currentChanged", GLib.Variant("(s)", (current,)))
    return True

def method_call(connection, sender, path, iface, method, params, invocation):
    global current
    args = params.unpack()
    if method == "AddDesktop":
        if any(i[0] == args[0] for i in names):
            invocation.return_dbus_error("local.DynamicIsland.Error", "Already exists")
            return
        names.append(tuple(args))
        emit(connection, "desktopCreated", GLib.Variant("(s)", (args[0],)))
        emit(connection, "countChanged", GLib.Variant("(u)", (len(names),)))
    elif method == "RemoveDesktop":
        if len(names) <= 1 or not any(i[0] == args[0] for i in names):
            invocation.return_dbus_error("local.DynamicIsland.Error", "Cannot remove")
            return
        names[:] = [item for item in names if item[0] != args[0]]
        if current == args[0]:
            current = names[0][0]
            emit(connection, "currentChanged", GLib.Variant("(s)", (current,)))
        emit(connection, "desktopRemoved", GLib.Variant("(s)", (args[0],)))
        emit(connection, "countChanged", GLib.Variant("(u)", (len(names),)))
    elif method == "RenameDesktop":
        names[:] = [(uuid, args[1] if uuid == args[0] else name) for uuid, name in names]
        emit(connection, "desktopDataChanged", GLib.Variant("(s)", (args[0],)))
    else:
        invocation.return_dbus_error("local.DynamicIsland.Error", "Unknown method")
        return
    invocation.return_value(None)

node = Gio.DBusNodeInfo.new_for_xml(XML)
connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
connection.register_object(PATH, node.interfaces[0], None, get_property, set_property)
connection.register_object(PATH, node.interfaces[1], method_call, None, None)
reply = connection.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus",
    "org.freedesktop.DBus", "RequestName", GLib.Variant("(su)", (BUS_NAME, 4)),
    GLib.VariantType.new("(u)"), Gio.DBusCallFlags.NONE, 2000, None)
if reply.unpack() != (1,):
    raise SystemExit("Fixture could not own name; refusing to replace an existing KWin")
print("fixture: ready", flush=True)
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, lambda: (loop.quit(), False)[1])
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, lambda: (loop.quit(), False)[1])
loop.run()
