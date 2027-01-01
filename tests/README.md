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
tests/run-notification-expiry.sh
```

The first uses synthetic app catalogs including duplicate display names,
Unicode queries and hidden entries; it checks exact old result identity/order,
the calculator, calendar rollover, and identical/changed wallpaper models.
The second takes about 17 seconds and tests bounded local app-label retention
using a synthetic notification worker. It never contacts a session bus or
changes the production polling interval. Neither test measures GPU FPS or
physical desktop memory.
