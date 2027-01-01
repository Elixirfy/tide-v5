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
configuration or core daemon is touched.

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
owner/connection changes, fresh-only ID and clear/lease/TTL, verified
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
