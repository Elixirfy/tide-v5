"""Bounded, in-memory Freedesktop notification policy; no transport or desktop I/O."""
from collections import OrderedDict
from dataclasses import dataclass, field
import re
import time
import unicodedata
from notification_probe import (
    SECRET_APP, SECRET_CONTENT, TITLE_LIMIT, BODY_LIMIT,
    normalize_text, truncate_text, sanitize_app, sanitize_desktop,
)

ACTIVE_LIMIT = 64
HISTORY_LIMIT = 30
DEFAULT_MS = 6000
MAX_ACTIONS = 6
MAX_TEXT_BYTES = 1024
OWNER = re.compile(r"^:[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)+$")
ACTION = re.compile(r"^[^\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]{1,80}$")
NATIVE_TAGS = {"b", "/b", "i", "/i", "u", "/u", "br", "br/", "br /", "/br", "/a"}
ENTITY = {"&lt;": "<", "&gt;": ">", "&amp;": "&", "&quot;": '"', "&apos;": "'"}


def limited(value):
    if not isinstance(value, str):
        return ""
    return value[:MAX_TEXT_BYTES].encode("utf-8", errors="ignore")[:MAX_TEXT_BYTES].decode("utf-8", errors="ignore")


def native_body(text):
    """Same known-tag/entity behavior as vendored Noctalia 5.8 sanitizeMarkup."""
    text = limited(text)
    output = []
    i = 0
    while i < len(text):
        if text[i] == "<":
            end = text.find(">", i + 1)
            if end >= 0:
                tag = text[i + 1:end].strip().lower()
                if tag in NATIVE_TAGS or tag.startswith(("a href=", "img src=")):
                    if tag in {"br", "br/", "br /"}:
                        output.append("\n")
                    i = end + 1
                    continue
        if text[i] == "&":
            entity = next((key for key in ENTITY if text.startswith(key, i)), None)
            if entity:
                output.append(ENTITY[entity])
                i += len(entity)
                continue
        output.append(text[i])
        i += 1
    return "".join(output)


def sanitize(app, title, body, desktop, category, raw_actions):
    app, desktop, category = map(limited, (app, desktop, category))
    title = normalize_text(limited(title)) or ""
    body = normalize_text(native_body(body)) or ""
    auth = unicodedata.normalize("NFKC", title + " " + body).casefold()
    auth = "".join(c for c in auth if unicodedata.category(c) != "Cf")
    sensitive = any(SECRET_APP.search(s) for s in (app, desktop, category)) or SECRET_CONTENT.search(auth)
    safe_app, safe_desktop = sanitize_app(app), sanitize_desktop(desktop)
    if sensitive or not (safe_app or safe_desktop):
        return ("", "", "", "", (), True)
    actions = []
    seen = set()
    for key, label in raw_actions[:MAX_ACTIONS]:
        if not isinstance(key, str) or not ACTION.fullmatch(key) or key == "inline-reply" or key in seen:
            continue
        label = normalize_text(limited(label)) or ""
        if not label and key != "default":
            continue
        if SECRET_CONTENT.search(unicodedata.normalize("NFKC", label).casefold()):
            continue
        seen.add(key)
        actions.append((key, truncate_text(label, 48)))
    return (safe_app, truncate_text(title, TITLE_LIMIT), truncate_text(body, BODY_LIMIT),
            safe_desktop, tuple(actions), False)


@dataclass
class Record:
    ident: int
    sender: str
    app: str
    title: str
    body: str
    desktop: str
    actions: tuple
    urgency: int
    transient: bool
    resident: bool
    sensitive: bool
    expiry: float | None
    timestamp: float
    revision: int = 1
    sender_alive: bool = True

    def public(self, active=True, icon=""):
        return {
            "id": self.ident, "revision": self.revision, "app": self.app,
            "title": self.title, "body": self.body, "desktopEntry": self.desktop,
            "verifiedIcon": icon, "active": active,
            "actions": [{"key": k, "label": v} for k, v in self.actions] if active and self.sender_alive else [],
        }

    def fingerprint(self):
        return (self.app, self.title, self.body, self.desktop, self.actions,
                self.urgency, self.transient, self.resident, self.sensitive)


@dataclass
class Store:
    emit: object
    clock: object = time.monotonic
    active: OrderedDict = field(default_factory=OrderedDict)
    history: OrderedDict = field(default_factory=OrderedDict)
    next_id: int = 1
    history_revision: int = 0

    def allocate(self):
        for _ in range(ACTIVE_LIMIT + HISTORY_LIMIT + 1):
            ident = self.next_id
            self.next_id = 1 if ident == 0xFFFFFFFF else ident + 1
            if ident not in self.active and ident not in self.history:
                return ident
        raise RuntimeError("ID space unavailable")

    def close(self, ident, reason, sender=None):
        record = self.active.get(ident)
        if record is None or sender is not None and (sender != record.sender or not record.sender_alive):
            return False
        del self.active[ident]
        if not record.sensitive:
            self.history_revision += 1
        self.emit("closed", record, reason)
        return True

    def expire(self):
        now = self.clock()
        for ident, record in list(self.active.items()):
            if record.expiry is not None and record.expiry <= now:
                self.close(ident, 1)

    def disconnect(self, sender):
        now = self.clock()
        for ident, record in list(self.active.items()):
            if record.sender != sender or not record.sender_alive:
                continue
            # A short-lived client can exit immediately after Notify. The
            # accepted notification still belongs to that original unique
            # name, but must never address or be replaced by a later sender.
            record.sender_alive = False
            record.actions = ()
            record.revision += 1
            if record.sensitive:
                self.close(ident, 4)
                continue
            if record.expiry is None:
                record.expiry = now + DEFAULT_MS / 1000
            self.history_revision += 1

    def notify(self, sender, replaces, app, title, body, desktop, category, actions,
               urgency=1, transient=False, resident=False, timeout=-1):
        if not OWNER.fullmatch(sender):
            raise ValueError("Invalid sender")
        clean_app, title, body, desktop, actions, sensitive = sanitize(
            app, title, body, desktop, category, actions)
        now = self.clock()
        previous = self.active.get(replaces)
        if previous is not None and (previous.sender != sender or not previous.sender_alive):
            previous = None
        duration = DEFAULT_MS if timeout < 0 else timeout
        # A sender may request permanent; bounded active quota is still enforced.
        expiry = None if duration == 0 else now + min(duration, 2_147_483_647) / 1000
        candidate = Record(previous.ident if previous else 0, sender, clean_app, title, body,
                           desktop, actions, urgency, transient, resident, sensitive, expiry, now)
        if previous:
            if candidate.fingerprint() == previous.fingerprint():
                previous.expiry = expiry
                return previous.ident, False
            candidate.revision = previous.revision + 1
        else:
            # No cross-sender duplicate or ID reuse.
            if not sensitive:
                for existing in reversed(self.active.values()):
                    if (existing.sender_alive and existing.sender == sender and now - existing.timestamp < 1
                            and existing.fingerprint() == candidate.fingerprint()):
                        return existing.ident, False
            while len(self.active) >= ACTIVE_LIMIT:
                victim = next((r for r in self.active.values() if r.urgency != 2),
                              next(iter(self.active.values())))
                self.close(victim.ident, 1)
            candidate.ident = self.allocate()
        self.active[candidate.ident] = candidate
        self.active.move_to_end(candidate.ident)
        if candidate.urgency != 0 and not transient and not sensitive:
            self.history[candidate.ident] = candidate
            self.history.move_to_end(candidate.ident)
            while len(self.history) > HISTORY_LIMIT:
                self.history.popitem(last=False)
        else:
            self.history.pop(candidate.ident, None)
        if not candidate.sensitive or (previous is not None and not previous.sensitive):
            self.history_revision += 1
        return candidate.ident, True

    def user_dismiss(self, ident, revision):
        record = self.active.get(ident)
        if record is None or revision != record.revision:
            return False
        return self.close(ident, 2)

    def user_invoke(self, ident, revision, key):
        record = self.active.get(ident)
        if (record is None or revision != record.revision or record.sensitive
                or not record.sender_alive or key not in {pair[0] for pair in record.actions}):
            return False
        self.emit("action", record, key)
        if not record.resident:
            self.close(ident, 2)
        return True

    def clear_history(self):
        if self.history:
            self.history.clear()
            self.history_revision += 1

    def history_entries(self):
        rows = dict(self.history)
        rows.update((ident, record) for ident, record in self.active.items() if not record.sensitive)
        newest = sorted(rows.values(), key=lambda record: record.timestamp, reverse=True)[:HISTORY_LIMIT]
        return [record.public(record.ident in self.active) for record in newest]
