#!/usr/bin/env python3
"""Noctalia v5.8 active-notification indicator; local metadata only.

No monitoring/eavesdropping, notification ownership, history reads, actions,
network or disk writes. The nonstandard read-only GetNotifications method is
registered by Noctalia itself. Its response necessarily includes content;
we discard it immediately and never emit title/body/actions/icon/image. Only
ID and optional short application label survive in memory. All status checks
fail closed. The initial active snapshot is a baseline, never replayed.
"""
import json
import re
import subprocess
import time
import tomllib

try:
    from gi.repository import Gio, GLib
except ImportError:
    Gio = GLib = None

INTERVAL = 1.0  # one bounded local active-snapshot query each second
IDLE_GATE_INTERVAL = 15.0
ACTIVE_GATE_INTERVAL = 1.0
BANNER_WINDOW = 11.0
RETRY_INTERVAL = 5.0
MAX_RESPONSE = 2_000_000
BUS = 'org.freedesktop.Notifications'
BUS_CMD = ['busctl', '--user', '--timeout=1s', '--auto-start=no',
           '--json=short', 'call', BUS, '/org/freedesktop/Notifications', BUS]
SECRET_APP = re.compile(r'(?i)(polkit|keyring|secret.service|password|passkey|authenticat|bitwarden|keepass|1password|kwallet|pinentry)')


def command(argv):
    try:
        p = subprocess.run(argv, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, timeout=1.5,
                           check=False)
        if len(p.stdout) > MAX_RESPONSE or p.returncode != 0:
            return None
        return p.stdout.decode('utf-8', errors='strict').strip()
    except (OSError, UnicodeError, subprocess.TimeoutExpired):
        return None


def bus(method):
    text = command(BUS_CMD + [method])
    if text is None:
        return None
    try:
        return json.loads(text)
    except (AttributeError, TypeError, ValueError, RecursionError):
        return None


def call_noctalia(*args):
    # Commands and arguments are fixed, never populated with notification data.
    return command(['noctalia-kwe', 'msg', *args])


def extract_data(payload, expected_type):
    if not isinstance(payload, dict) or payload.get('type') != expected_type:
        return None
    return payload.get('data')


def sanitize_app(value):
    if not isinstance(value, str) or not value or len(value) > 48:
        return ''
    # Only application-label-shaped plain text. No URLs, markup, path, control
    # characters, multiline text, punctuation-heavy or authentication labels.
    if SECRET_APP.search(value) or not all(c.isalnum() or c in ' ._+-' for c in value):
        return ''
    if not any(c.isalpha() for c in value):
        return ''
    return ' '.join(value.split())[:48]


def decode_active(payload):
    """Decode only the ID and app_name variant, never access body or summary."""
    data = extract_data(payload, 'aa{sv}')
    if not isinstance(data, list) or len(data) != 1 or not isinstance(data[0], list):
        return None
    if len(data[0]) > 1024:
        return None
    result = {}
    for row in data[0]:
        if not isinstance(row, dict):
            return None
        ident = extract_data(row.get('id'), 'u')
        if type(ident) is not int or not 0 < ident <= 0xffffffff or ident in result:
            return None
        app = extract_data(row.get('app_name'), 's')
        category = extract_data(row.get('category'), 's')
        # Generic indicators should not surface known authentication/password
        # manager categories. Never inspect the notification title/body.
        if isinstance(app, str) and SECRET_APP.search(app):
            result[ident] = None
            continue
        if isinstance(category, str) and SECRET_APP.search(category):
            result[ident] = None
            continue
        result[ident] = sanitize_app(app)
    return result


def decode_gio_active(reply):
    """Read only whitelisted GVariant fields; no whole-payload unpack."""
    if GLib is None or reply.get_type_string() != '(aa{sv})' or reply.get_size() > MAX_RESPONSE:
        return None
    records = reply.get_child_value(0)
    if records.n_children() > 1024:
        return None
    result = {}
    id_type = GLib.VariantType.new('u')
    name_type = GLib.VariantType.new('s')
    for index in range(records.n_children()):
        row = records.get_child_value(index)
        ident = row.lookup_value('id', id_type)
        if ident is None:
            return None
        ident = ident.get_uint32()
        if not 0 < ident <= 0xffffffff or ident in result:
            return None
        app = row.lookup_value('app_name', name_type)
        app = app.get_string() if app is not None else ''
        category = row.lookup_value('category', name_type)
        category = category.get_string() if category is not None else ''
        if SECRET_APP.search(app) or SECRET_APP.search(category):
            result[ident] = None
        else:
            result[ident] = sanitize_app(app)
    return result


class LocalBus:
    """Use the existing system GIO binding and a persistent session D-Bus
    connection when available. Only if the import is missing use busctl;
    never fall back to bypass an access or transport denial.
    """
    def __init__(self):
        self.connection = None

    def gio_call(self, method, signature):
        try:
            if self.connection is None or self.connection.is_closed():
                self.connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            return self.connection.call_sync(
                BUS, '/org/freedesktop/Notifications', BUS, method, None,
                GLib.VariantType.new(signature), Gio.DBusCallFlags.NO_AUTO_START,
                1000, None)
        except (GLib.Error, OSError):
            self.connection = None
            return None

    def server(self):
        if Gio is None:
            return bus('GetServerInformation')
        result = self.gio_call('GetServerInformation', '(ssss)')
        if result is None:
            return None
        return {'type': 'ssss', 'data': list(result.unpack())}

    def active(self):
        if Gio is None:
            return decode_active(bus('GetNotifications'))
        result = self.gio_call('GetNotifications', '(aa{sv})')
        if result is None:
            return None
        return decode_gio_active(result)


def valid_server(payload):
    data = extract_data(payload, 'ssss')
    return (isinstance(data, list) and len(data) == 4
            and data[0] == 'noctalia' and data[1] == 'noctalia-dev'
            and isinstance(data[2], str) and bool(re.match(r'^5\.8(?:\.|$)', data[2])))


def decode_gate(server, status, dnd, config):
    """Return (available, safe, show_app_name) from verified exact responses."""
    if not valid_server(server):
        return False, False, False
    try:
        status = json.loads(status)
        settings = tomllib.loads(config)
    except (AttributeError, TypeError, ValueError, RecursionError):
        return True, False, False
    if not isinstance(status, dict) or status.get('locked') is not False or dnd != 'off':
        return True, False, False
    # config-get <section> prints effective TOML. Accept an explicit section
    # wrapper or the table itself, but no guessed default if a safety key is
    # absent. Legacy blacklist and all custom filters disable mirroring; a
    # hidden toast retained for history also appears in GetNotifications.
    if 'notification' in settings:
        settings = settings['notification']
    if not isinstance(settings, dict) or settings.get('enable_daemon') is not True:
        return True, False, False
    if settings.get('filter', {}) != {} or settings.get('filter_order', []) != [] or settings.get('blacklist', []) != []:
        return True, False, False
    # Avoid displaying on another monitor when the actual toast routing is
    # restricted. User can still use Noctalia's own notifications as before.
    if settings.get('monitors') != [] or settings.get('follow_focused_output') is not False:
        return True, False, False
    show_app = settings.get('show_app_name')
    if type(show_app) is not bool:
        return True, False, False
    return True, True, show_app


class Noctalia:
    def __init__(self):
        self.local_bus = LocalBus()

    def gate(self):
        # Identity and local status only. No history or credential reads.
        server = self.local_bus.server()
        if not valid_server(server):
            return False, False, False
        status = call_noctalia('status')
        try:
            if json.loads(status).get('locked') is not False:
                return True, False, False
        except (AttributeError, TypeError, ValueError):
            return True, False, False
        dnd = call_noctalia('notification-dnd-status')
        if dnd != 'off':
            return True, False, False
        return decode_gate(server, status, dnd, call_noctalia('config-get', 'notification'))

    def sample(self):
        # Raw payload dies in this expression; no fields other than ID and
        # sanitized label/category are accessed, printed, stored or transmitted.
        return self.local_bus.active()


class Watcher:
    def __init__(self, backend):
        self.backend = backend
        self.available = False
        self.safe = False
        self.show_app = False
        self.baseline = None
        self.next_gate = 0.0
        self.banner_until = 0.0
        self.retry_interval = RETRY_INTERVAL

    def clear(self, now, available):
        self.available = available
        self.safe = False
        self.show_app = False
        self.baseline = None
        self.banner_until = 0.0
        self.next_gate = now + self.retry_interval
        self.retry_interval = min(30.0, self.retry_interval * 2)

    def check_gate(self, now):
        available, safe, show_app = self.backend.gate()
        if not (available and safe):
            self.clear(now, available)
            return False
        if not self.safe:
            self.baseline = None
        self.available = True
        self.safe = True
        self.show_app = show_app
        self.retry_interval = RETRY_INTERVAL
        self.next_gate = now + (ACTIVE_GATE_INTERVAL if now < self.banner_until else IDLE_GATE_INTERVAL)
        return True

    def packet(self, arrivals=None):
        return {'available': self.available, 'safeToShow': self.safe,
                'arrivals': arrivals or []}

    def tick(self, now):
        if now >= self.next_gate:
            if not self.check_gate(now):
                return self.packet()
        if not self.safe:
            return self.packet()
        rows = self.backend.sample()
        if rows is None:
            # Unsupported API/daemon restart/invalid response. Nothing is shown.
            self.clear(now, False)
            return self.packet()
        current = set(rows)
        if self.baseline is None:
            self.baseline = current
            return self.packet()
        additions = [ident for ident in rows if ident not in self.baseline]
        self.baseline = current
        eligible = [ident for ident in additions if rows[ident] is not None]
        if not eligible:
            return self.packet()
        # Reconfirm lock/DND and effective policy immediately before every new
        # arrival, even if the periodic gate just ran. Gate failure discards
        # events; recovery establishes a fresh baseline, never a backlog.
        if not self.check_gate(now):
            return self.packet()
        self.banner_until = now + BANNER_WINDOW
        self.next_gate = min(self.next_gate, now + ACTIVE_GATE_INTERVAL)
        # Bursts collapse to at most the newest five local indicators; no content.
        arrivals = [{'app': rows[ident] if self.show_app else ''} for ident in eligible[-5:]]
        return self.packet(arrivals)


def main():
    watcher = Watcher(Noctalia())
    last_state = None
    # One persistent, non-networked process; GIO keeps one D-Bus connection
    # without subprocesses per idle tick. Status/filter checks are
    # event-triggered, plus a slow idle refresh.
    while True:
        started = time.monotonic()
        packet = watcher.tick(started)
        state = (packet['available'], packet['safeToShow'])
        if state != last_state or packet['arrivals']:
            print(json.dumps(packet, ensure_ascii=False, separators=(',', ':')), flush=True)
            last_state = state
        target = started + INTERVAL if watcher.safe else max(started + INTERVAL, watcher.next_gate)
        time.sleep(max(0.1, target - time.monotonic()))


if __name__ == '__main__':
    main()
