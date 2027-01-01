# Test harnesses

See [island-test-release](../.agents/skills/island-test-release/SKILL.md)
for commands, test scope, source packaging and real-session acceptance.
`VERIFICATION.md` records the measured results and known limits.

Test-only fake CLIs under `bin/`, `scheme-bin/` and
`notification-fixture/` must not be put on production PATH or copied
over real services. Input/visual fixtures are synthetic role
values, not a real desktop/hardware capture.

## Supervisor regression

Run `python3 tests/test_supervisor.py` (optional case-name substrings).
The real controller entry point, process ownership, lock, journal, fork,
pipe and pidfd are exercised; only Noctalia, KWin busctl and QS CLI are
fixture executables in isolated temp PATH/HOME/XDG. Includes crash,
delayed hide/worker SIGKILL, partial IPC, update/recovery, stale metadata,
multi-output/bar and rollback races. No actual bar, compositor, native
configuration or core daemon is touched. Also run `python3 tests/test_chaos.py`
for interrupted startup, final transfer races, corrupt journals/markers,
failed signaling, output loss and concurrent toggles.

## Code-efficiency regression

From the project root, with Quickshell 0.3.2 available (or set `QS_BIN`):

```sh
ISLAND_PREVIEW_QML=optimization-regression.qml tests/input/render-preview.sh . /tmp/island-optimization
```

Uses synthetic app catalogs including duplicate display names, Unicode
queries and hidden entries; checks exact result identity/order, calculator,
calendar rollover, and identical/changed wallpaper models.

## Notification preview regression

```sh
tests/run-notifications.sh
tests/run-notification-expiry.sh
tests/run-state.sh
tests/run-shell-adapter.sh .
ISLAND_PREVIEW_LOCALE=en_US.UTF-8 tests/run-input.sh
ISLAND_PREVIEW_LOCALE=vi_VN.UTF-8 tests/run-input.sh
```

Synthetic live snapshots/pipe packets only: native processed text (literal
angles/entities), Unicode, auth-specific redaction, malformed inputs,
owner/connection changes, post-gate resample, generation/sequence baseline
fence, replay suppression, fresh-only ID and clear/lease/TTL, verified
local image roots, no app-name label or content in status. The expiry
test now verifies actual current preview display/lease instead of the
removed unused metadata ring. Native history handoff is idempotent.
Render `tests/input/preview.qml` for synthetic short/long/media/ordinary/
body-only/generic visual cases. No real notification, history or user
desktop is accessed. If whole-shell adapter crashes in Qt ABI-mismatched
offscreen runtime, preserve the failure log; focused root notification
checks use:
```sh
ISLAND_TEST_NOTIFICATION_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .
```
This is intentionally narrower than the full adapter and not native Wayland proof.

## Adversarial backend and picker regressions

```sh
QS_BIN=qs tests/run-adversary-backends.sh /tmp/island-backend-adversary
QS_BIN=qs tests/run-adversary-ui.sh /tmp/island-ui-adversary
tests/palette-retry-test.sh "${QS_BIN:-qs}"
tests/run-launcher-catalog.sh
tests/run-adversarial-input.sh /tmp/island-input-adversary
```

Synthetic fixtures assert exact wallpaper resolved mode and monitor precedence,
confirmed writes/readback, stale candidate rejection, live visible refresh,
workspace topology validation and stable UUID selection, absent-device
settings access, palette preview recovery/stale artwork and launcher
stable app ID when the catalog changes. QtTest adversarial input verifies
workspace active keyboard grace vs idle, topology changes, rapid click/Esc
during morph, pointer/pin and bilingual/compact notification interactions. No test writes
to native services or the Fedora configuration.

## Island preview Control Center toggle

Run `python3 tests/test_notification_preference.py` for the strict bounded
bool, restart readback and nofollow/atomic write checks. The per-shell
state path is not project config or Noctalia; tests use temporary paths.
The focused root adapter also checks disabling an active preview, queued
re-enable with fresh baseline, status privacy and unchanged reserve.

```sh
QS_BIN=qs tests/notification-toggle-fixture/run-preference.sh . /tmp/island-toggle-pref
QS_BIN=qs tests/notification-toggle-fixture/run-service-toggle.sh . /tmp/island-toggle-worker
QS_BIN=qs tests/run-notification-toggle-ui.sh /tmp/island-toggle-ui
```

Fresh off/on process restarts, malformed state, blocked symlink/FIFO/link
paths and no notification worker when saved off or hard Config-off. Synthetic
worker emits delayed SIGTERM output to verify the generation fence and
rapid re-enable. Native QtTest actual mouse, keyboard, DND independence,
compact EN/VI, repeated keyboard activity and deliberate idle collapse.
No real notifications, no native configuration.

Run `python3 tests/test_update.py` for guarded update CLI tests: real local
Git repositories with a synthetic fetch transport and desktop backend.
No access to the production remote or desktop is needed.
Run `python3 tests/test_launch.py` for the install-once external launcher
contract; the update suite also exercises launcher + actual local Git +
guarded controller together.

Independent notification backend: run
`/usr/bin/python3 tests/test_independent_notification_core.py` (pure policy)
and `/usr/bin/python3 tests/test_independent_notification_protocol.py`
(actual GLib Variants and private protocol with mocked native lock).
`tests/run-independent-notification-dbus.sh` creates its own private
temporary D-Bus socket and fake Noctalia CLI; it refuses any other bus
address. Never point this integration test at the user's session.

`python3 tests/test_independent_handoff.py`: synthetic end-to-end manual opt-in, owner conflict/malformed bus fail-closed, environment scrubbing, post-hide owner race and rollback without native configuration writes.
