#!/usr/bin/env python3
"""Read-only Noctalia active preview; no history, notification ownership or actions.

Only a newly eligible active ID is decoded after the policy gate. The visible
preview is bounded and sent through the private worker pipe; no content logs
or history. Subsequent snapshots validate that ID, never replay old content.
"""
import configparser
import hashlib
import os
from pathlib import Path
import stat
import struct
import xml.etree.ElementTree as ElementTree
import json
import re
import subprocess
import sys
import time
import tomllib
import unicodedata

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
BUS_CMD = ['busctl', '--user', '--timeout=1s', '--auto-start=no', '--json=short', 'call']
SECRET_APP = re.compile(r'(?i)(polkit|keyring|secret.service|password|passkey|authenticat|bitwarden|keepass|1password|kwallet|pinentry)')
SECRET_CONTENT = re.compile(r'(?i)(?<!\w)(?:one[- ]time (?:password|code|passcode)|(?:verification|security|authentication|sign[- ]in|login|2fa|mfa|otp) (?:code|passcode)|password reset|mã (?:xác thực|xác minh|bảo mật|đăng nhập|otp)|mật khẩu dùng một lần)(?!\w)')
DESKTOP_ID = re.compile(r'^[A-Za-z0-9][A-Za-z0-9._+-]{0,119}$')
UNIQUE_OWNER = re.compile(r'^:[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)+$')
TITLE_LIMIT = 80
BODY_LIMIT = 180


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


def bus(method, owner=BUS):
    text = command(BUS_CMD + [owner, '/org/freedesktop/Notifications', BUS, method])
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


def sanitize_desktop(value):
    return value if isinstance(value, str) and DESKTOP_ID.fullmatch(value) and '..' not in value else ''


def bounded_file(path, root, limit):
    try:
        canonical_root = root.resolve(strict=True)
        canonical = path.resolve(strict=True)
        canonical.relative_to(canonical_root)
        fd = os.open(canonical, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
        with os.fdopen(fd, 'rb') as stream:
            Path(f'/proc/self/fd/{stream.fileno()}').resolve(strict=True).relative_to(canonical_root)
            info = os.fstat(stream.fileno())
            if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= limit:
                return None
            data = stream.read(limit + 1)
        return (canonical, data) if len(data) <= limit else None
    except (OSError, ValueError, RuntimeError):
        return None


def valid_icon_bytes(path, data):
    suffix = path.suffix.lower()
    if suffix == '.png':
        if len(data) < 24 or data[:8] != b'\x89PNG\r\n\x1a\n' or data[12:16] != b'IHDR':
            return False
        width, height = struct.unpack('>II', data[16:24])
        return 0 < width <= 1024 and 0 < height <= 1024
    if suffix != '.svg' or any(marker in data.upper() for marker in (b'<!DOCTYPE', b'<!ENTITY', b'<?XML-STYLESHEET')):
        return False
    try:
        tree = ElementTree.fromstring(data)
    except (ElementTree.ParseError, ValueError, RecursionError):
        return False
    if tree.tag.rsplit('}', 1)[-1] != 'svg':
        return False
    for node in tree.iter():
        if node.tag.rsplit('}', 1)[-1].lower() in ('script', 'foreignobject', 'image'):
            return False
        for key, value in node.attrib.items():
            attr = key.rsplit('}', 1)[-1].lower()
            if attr.startswith('on') or '@import' in value.lower():
                return False
            if attr in ('href', 'src') and not value.startswith('#'):
                return False
            if re.search(r'url\s*\(', value, re.I) and not re.fullmatch(r'url\(\s*#[A-Za-z0-9_.-]+\s*\)', value, re.I):
                return False
        if node.text and re.search(r'url\s*\(|@import', node.text, re.I):
            return False
    return True


def installed_icon_file(desktop):
    """Only one exact installed desktop ID; never consume a notification icon hint."""
    desktop = sanitize_desktop(desktop)
    if not desktop:
        return ''
    filename = desktop if desktop.endswith('.desktop') else desktop + '.desktop'
    home = Path.home()
    data_home = Path(os.environ.get('XDG_DATA_HOME') or home / '.local/share')
    data_dirs = [Path(value) for value in (os.environ.get('XDG_DATA_DIRS') or '/usr/local/share:/usr/share').split(':') if value]
    roots = [root for root in [data_home, *data_dirs] if root.is_absolute()]
    for root in roots:
        apps = root / 'applications'
        item = bounded_file(apps / filename, apps, 262144)
        if item is None:
            continue
        try:
            parser = configparser.ConfigParser(interpolation=None, strict=False)
            parser.optionxform = str
            parser.read_string(item[1].decode('utf-8', errors='strict'))
            icon = parser['Desktop Entry'].get('Icon', '')
        except (configparser.Error, UnicodeError, KeyError):
            return ''
        if not icon.startswith('/') or len(icon) > 512 or any(ord(c) < 32 for c in icon):
            return ''
        icon_roots = [home / '.icons']
        for data in roots:
            icon_roots.extend((data / 'icons', data / 'pixmaps'))
        for icon_root in icon_roots:
            selected = bounded_file(Path(icon), icon_root, 1048576)
            if selected and len(str(selected[0])) <= 512 and valid_icon_bytes(*selected):
                return str(selected[0])
        return ''
    return ''


def normalize_text(value):
    if not isinstance(value, str) or len(value) > 4096:
        return None
    # GetNotifications already supplies native processed text. No second
    # HTML interpretation or entity decoding; compact plain excerpt only.
    text = unicodedata.normalize('NFC', value)
    text = ''.join(' ' if c.isspace() else c
                   for c in text
                   if c.isspace() or unicodedata.category(c) not in ('Cc', 'Cf', 'Cs')
                   or c in ('\u200c', '\u200d'))
    return ' '.join(text.split())


def truncate_text(text, limit):
    if len(text) <= limit:
        return text
    cut = limit - 1
    while cut > 0 and ((unicodedata.category(text[cut]).startswith('M') or text[cut] in ('\u200c', '\u200d')
                        or 0x1F3FB <= ord(text[cut]) <= 0x1F3FF)
                       or text[cut - 1] in ('\u200c', '\u200d')):
        cut -= 1
    if cut > 0 and 0x1F1E6 <= ord(text[cut]) <= 0x1F1FF:
        start = cut
        while start > 0 and 0x1F1E6 <= ord(text[start - 1]) <= 0x1F1FF:
            start -= 1
        if (cut - start) % 2:
            cut -= 1
    return text[:cut].rstrip() + '…'


def sanitize_text(value, limit):
    text = normalize_text(value)
    return truncate_text(text, limit) if text is not None else None


class ActiveSnapshot:
    def __init__(self, labels, rows, read_string):
        self.labels = labels
        self.rows = rows
        self.read_string = read_string

    def preview(self, ident, show_app):
        meta = self.labels.get(ident)
        if meta is None:
            return None
        app, desktop = meta
        result = {'id': ident, 'app': app if show_app else '', 'desktopEntry': desktop,
                  'title': '', 'body': ''}
        if not (app or desktop):
            return result
        row = self.rows[ident]
        raw_title = self.read_string(row, 'summary')
        raw_body = self.read_string(row, 'body')
        title = normalize_text(raw_title)
        body = normalize_text(raw_body)
        if title is None or body is None:
            return result
        auth_text = unicodedata.normalize('NFKC', title + ' ' + body).casefold()
        auth_text = ''.join(c for c in auth_text if unicodedata.category(c) != 'Cf')
        if SECRET_CONTENT.search(auth_text):
            return result
        result.update(title=truncate_text(title, TITLE_LIMIT), body=truncate_text(body, BODY_LIMIT))
        return result


def eligible_label(app, category, desktop):
    if not all(isinstance(value, str) for value in (app, category, desktop)):
        return None
    if any(SECRET_APP.search(value) for value in (app, category, desktop)):
        return None
    return sanitize_app(app), sanitize_desktop(desktop)


def decode_active(payload):
    data = extract_data(payload, 'aa{sv}')
    if not isinstance(data, list) or len(data) != 1 or not isinstance(data[0], list) or len(data[0]) > 1024:
        return None
    labels, rows = {}, {}
    def read(row, key):
        return extract_data(row.get(key), 's')
    for row in data[0]:
        if not isinstance(row, dict):
            return None
        ident = extract_data(row.get('id'), 'u')
        if type(ident) is not int or not 0 < ident <= 0xffffffff or ident in labels:
            return None
        labels[ident] = eligible_label(read(row, 'app_name'), read(row, 'category'), read(row, 'desktop_entry'))
        rows[ident] = row
    return ActiveSnapshot(labels, rows, read)


def decode_gio_active(reply):
    if GLib is None or reply.get_type_string() != '(aa{sv})' or reply.get_size() > MAX_RESPONSE:
        return None
    records = reply.get_child_value(0)
    if records.n_children() > 1024:
        return None
    labels, rows = {}, {}
    id_type = GLib.VariantType.new('u')
    name_type = GLib.VariantType.new('s')
    def read(row, key):
        value = row.lookup_value(key, name_type)
        return value.get_string() if value is not None else None
    for index in range(records.n_children()):
        row = records.get_child_value(index)
        ident = row.lookup_value('id', id_type)
        if ident is None:
            return None
        ident = ident.get_uint32()
        if not 0 < ident <= 0xffffffff or ident in labels:
            return None
        labels[ident] = eligible_label(read(row, 'app_name'), read(row, 'category'), read(row, 'desktop_entry'))
        rows[ident] = row
    return ActiveSnapshot(labels, rows, read)


class LocalBus:
    """Pin the name owner at the existing gate, avoiding replay on replacement."""
    def __init__(self):
        self.connection = None
        self.owner = None
        self.connection_epoch = 0
        self.bus_id = None

    def connection_ready(self):
        if self.connection is None or self.connection.is_closed():
            self.connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            self.connection_epoch += 1
        return self.connection

    def resolve_owner(self):
        try:
            if Gio is None:
                dbus = BUS_CMD + ['org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus']
                ids = extract_data(json.loads(command(dbus + ['GetId'])), 's')
                bus_id = ids[0] if isinstance(ids, list) and len(ids) == 1 else None
                if not isinstance(bus_id, str) or not re.fullmatch(r'[0-9a-fA-F]{32}', bus_id):
                    return None
                if bus_id != self.bus_id:
                    self.bus_id = bus_id
                    self.connection_epoch += 1
                text = command(dbus + ['GetNameOwner', 's', BUS])
                values = extract_data(json.loads(text), 's')
                owner = values[0] if isinstance(values, list) and len(values) == 1 else None
            else:
                result = self.connection_ready().call_sync(
                    'org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus',
                    'GetNameOwner', GLib.Variant('(s)', (BUS,)), GLib.VariantType.new('(s)'),
                    Gio.DBusCallFlags.NO_AUTO_START, 1000, None)
                owner = result.get_child_value(0).get_string()
            return owner if isinstance(owner, str) and len(owner) <= 64 and UNIQUE_OWNER.fullmatch(owner) else None
        except (ValueError, TypeError, AttributeError, OSError, RecursionError):
            return None
        except Exception:
            self.connection = None
            return None

    def gio_call(self, method, signature):
        if not self.owner or self.connection is None or self.connection.is_closed():
            return None
        try:
            return self.connection.call_sync(
                self.owner, '/org/freedesktop/Notifications', BUS, method, None,
                GLib.VariantType.new(signature), Gio.DBusCallFlags.NO_AUTO_START, 1000, None)
        except (GLib.Error, OSError):
            self.connection = None
            return None

    def server(self):
        self.owner = self.resolve_owner()
        if not self.owner:
            return None
        if Gio is None:
            return bus('GetServerInformation', self.owner)
        result = self.gio_call('GetServerInformation', '(ssss)')
        return {'type': 'ssss', 'data': list(result.unpack())} if result is not None else None

    def active(self):
        if not self.owner:
            return None
        if Gio is None:
            return decode_active(bus('GetNotifications', self.owner))
        result = self.gio_call('GetNotifications', '(aa{sv})')
        return decode_gio_active(result) if result is not None else None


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
        owner = self.local_bus.owner
        epoch = self.local_bus.connection_epoch
        status = call_noctalia('status')
        try:
            if json.loads(status).get('locked') is not False:
                return True, False, False
        except (AttributeError, TypeError, ValueError):
            return True, False, False
        dnd = call_noctalia('notification-dnd-status')
        if dnd != 'off':
            return True, False, False
        result = decode_gate(server, status, dnd, call_noctalia('config-get', 'notification'))
        if result[1] and (self.local_bus.resolve_owner() != owner or self.local_bus.connection_epoch != epoch):
            self.local_bus.owner = None
            return False, False, False
        return result

    @property
    def identity(self):
        return (self.local_bus.connection_epoch, self.local_bus.owner) if self.local_bus.owner else None

    def sample(self):
        return self.local_bus.active()


def fingerprint(preview):
    return hashlib.blake2s(json.dumps(preview, ensure_ascii=False,
        sort_keys=True, separators=(',', ':')).encode('utf-8'), digest_size=16).digest()


class Watcher:
    def __init__(self, backend):
        self.backend = backend
        self.available = False
        self.safe = False
        self.show_app = False
        self.identity = None
        self.baseline = None
        self.next_gate = 0.0
        self.banner_id = None
        self.banner_fingerprint = None
        self.banner_until = 0.0
        self.clear_pending = False
        self.retry_interval = RETRY_INTERVAL

    def clear_preview(self):
        if self.banner_id is not None:
            self.clear_pending = True
        self.banner_id = None
        self.banner_fingerprint = None
        self.banner_until = 0.0

    def clear(self, now, available):
        self.available = available
        self.safe = False
        self.show_app = False
        self.identity = None
        self.baseline = None
        self.clear_preview()
        self.next_gate = now + self.retry_interval
        self.retry_interval = min(30.0, self.retry_interval * 2)

    def check_gate(self, now):
        available, safe, show_app = self.backend.gate()
        if not (available and safe):
            self.clear(now, available)
            return False
        identity = self.backend.identity
        if not identity:
            self.clear(now, False)
            return False
        if not self.safe or self.identity != identity:
            self.clear_preview()
            self.baseline = None
        elif self.show_app != show_app:
            self.clear_preview()
        self.identity = identity
        self.available = self.safe = True
        self.show_app = show_app
        self.retry_interval = RETRY_INTERVAL
        self.next_gate = now + (ACTIVE_GATE_INTERVAL if self.banner_id is not None else IDLE_GATE_INTERVAL)
        return True

    def packet(self, preview=None):
        result = {'available': self.available, 'safeToShow': self.safe,
                  'arrivals': [preview] if preview else [],
                  'activePreview': self.banner_id, 'clearPreview': self.clear_pending,
                  'baselineReady': self.safe and self.baseline is not None}
        self.clear_pending = False
        return result

    def tick(self, now):
        if self.banner_id is not None and now >= self.banner_until:
            self.clear_preview()
        if now >= self.next_gate and not self.check_gate(now):
            return self.packet()
        if not self.safe:
            return self.packet()
        snapshot = self.backend.sample()
        if snapshot is None:
            self.clear(now, False)
            return self.packet()
        current = set(snapshot.labels)
        if self.baseline is None:
            self.baseline = current
            return self.packet()
        additions = [ident for ident in snapshot.labels if ident not in self.baseline]
        self.baseline = current
        eligible = [ident for ident in additions if snapshot.labels[ident] is not None]
        if self.banner_id is not None:
            active = snapshot.preview(self.banner_id, self.show_app)
            if active is None or fingerprint(active) != self.banner_fingerprint:
                self.clear_preview()
        if not eligible:
            return self.packet()
        if not self.check_gate(now) or self.baseline is None:
            return self.packet()
        # Re-read the same pinned owner after the gate; the original candidate
        # may have closed or changed while status/filter IPC was in flight.
        confirmed = self.backend.sample()
        if confirmed is None:
            self.clear(now, False)
            return self.packet()
        if self.banner_id is not None:
            active = confirmed.preview(self.banner_id, self.show_app)
            if active is None or fingerprint(active) != self.banner_fingerprint:
                self.clear_preview()
        preview = confirmed.preview(eligible[-1], self.show_app)
        if preview is None:
            return self.packet()
        self.banner_id = preview['id']
        self.banner_fingerprint = fingerprint(preview)
        if isinstance(self.backend, Noctalia):
            preview['verifiedIcon'] = installed_icon_file(preview['desktopEntry'] or sanitize_desktop(preview['app']))
        self.banner_until = now + BANNER_WINDOW
        self.next_gate = min(self.next_gate, now + ACTIVE_GATE_INTERVAL)
        return self.packet(preview)


def main():
    if len(sys.argv) != 2 or not sys.argv[1].isdigit():
        return
    generation = int(sys.argv[1])
    if not 0 < generation <= 2147483647:
        return
    sequence = 0
    watcher = Watcher(Noctalia())
    last_state = None
    # One persistent, non-networked process; GIO keeps one D-Bus connection
    # without subprocesses per idle tick. Status/filter checks are
    # event-triggered, plus a slow idle refresh.
    while True:
        started = time.monotonic()
        packet = watcher.tick(started)
        state = (packet['available'], packet['safeToShow'], packet['baselineReady'])
        if state != last_state or packet['arrivals'] or packet['clearPreview'] or packet['activePreview'] is not None:
            sequence += 1
            packet.update(generation=generation, sequence=sequence)
            print(json.dumps(packet, ensure_ascii=False, separators=(',', ':')), flush=True)
            last_state = state
        del packet
        target = started + INTERVAL if watcher.safe else max(started + INTERVAL, watcher.next_gate)
        time.sleep(max(0.1, target - time.monotonic()))


if __name__ == '__main__':
    main()
