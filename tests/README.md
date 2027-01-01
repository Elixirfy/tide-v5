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

## Internal shortcut guard

Run `python3 tests/test_open_page.py` and `python3 tests/test_shortcut_desktop.py`. Uses the isolated supervisor
fixture and real controller to verify idempotent internal showMode
dispatch, inactive/other-checkout/stale/pending/locked/busy refusal and
rejected IPC without native fallback, start/stop or system settings changes.

## Code-efficiency regression

From the project root, with Quickshell 0.3.2 available (or set `QS_BIN`):

```sh
ISLAND_PREVIEW_QML=optimization-regression.qml tests/input/render-preview.sh . /tmp/island-optimization
```

Uses synthetic app catalogs including duplicate display names, Unicode
queries and hidden entries; checks exact result identity/order, calculator,
calendar rollover, and identical/changed wallpaper models.

## Active capture privacy regression

```sh
node tests/privacy-graph-test.cjs
LC_ALL=en_US.UTF-8 ISLAND_TEST_PRIVACY_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .
LC_ALL=vi_VN.UTF-8 ISLAND_TEST_ADAPTER_WIDTH=420 QT_SCALE_FACTOR=1.5 ISLAND_TEST_PRIVACY_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .
```

Pure JS graph test covers linked/unlinked/excluded/missing/unready endpoints,
video technical markers, mixed and duplicate captures, sanitized bounded app
names only behind explicit gate, and overflow. Actual-root adapter uses fake
PipeWire endpoint objects, native Noctalia CLI fixture and `privacy-fixture/`
busctl (synthetic registration ACK and lock/owner events only). Test real
pointer hover, active-only dot geometry and rows, timer cue, contrast and
accessibility, locale, DND/preview independence, lock/owner/ACK loss, stale
async status, backend disappearance, fixed reserve/surface and IPC redaction.
No real capture metadata, audio, video, application contents, notification
messages or user session bus is accessed. Native backend verification uses
only a private synthetic PipeWire graph; no direct V4L2 assertion.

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
LC_ALL=en_US.UTF-8 ISLAND_TEST_NOTIFICATION_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .
LC_ALL=vi_VN.UTF-8 QT_SCALE_FACTOR=1.5 ISLAND_TEST_ADAPTER_WIDTH=420 ISLAND_TEST_NOTIFICATION_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .
```
The focused actual-root assertions compare real idle clock and preview title/body
logical font sizes, system family, DemiBold weight, idle letter spacing and
actual label-derived intrinsic metric width; check short/intermediate/long,
body-only and localised generic banners, ellipsis, no overlapping text, no app
label and fixed reserve/height at wide EN and compact scaled VI. This is
intentionally narrower than the full adapter and not native Wayland proof.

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

If Fedora uses dbus-broker and lacks `dbus-run-session`, the private
test runner accepts absolute executable paths via `DBUS_RUN_SESSION`
and `DBUS_DAEMON`. For Fedora 45 x86_64 the official
[dbus-daemon RPM](https://dl.fedoraproject.org/pub/fedora/linux/updates/45/Everything/x86_64/Packages/d/dbus-daemon-1.16.6-1.fc45.x86_64.rpm)
(1.16.6-1.fc45; 189561 bytes) contains both. Before extracting, verify
the RPM signature on Fedora against its already-trusted Fedora key;
require successful signature verification, not merely digest checks.
Do not install the package, keys, services, or run package scripts.
For this exact download, SHA-256 is
`5fb3da8588146afcb988507364ee402912e3fa1e66c9907a4a74e822209832a9`.
Extract only the two regular files into a newly created private temporary
directory (never extract into /usr):

- `usr/bin/dbus-daemon` (228144 bytes),
  SHA-256 `fbfc607975706f73f95999cb97c444c13a93e0154d8942fb5a96b8341bbb27db`
- `usr/bin/dbus-run-session` (19768 bytes),
  SHA-256 `4b2269a4bcfe9b73bf4b1f8e0f2334b719d6629f3cd0900dfae62ef65f5db660`

For example use `rpm2archive -n` with a temporary tar stream or
`rpm2cpio`, but only extract those exact members. Check both member
hashes and `ldd` (no missing shared libraries); these binaries use the
Fedora-installed libdbus, libc, expat, selinux, audit, cap-ng and systemd
libraries. Do not install dependencies merely for the test. Run:

```bash
DBUS_RUN_SESSION="$private_dir/dbus-run-session" \
DBUS_DAEMON="$private_dir/dbus-daemon" \
  tests/run-independent-notification-dbus.sh
```

The runner still unsets inherited session-bus variables, uses its own
mode-0700 directory and minimal bus config without service activation,
and the test verifies the actual socket address before opening any
connection. Remove the private executable directory after the test.
Official metadata:
[dbus-daemon Fedora 45](https://packages.fedoraproject.org/pkgs/dbus/dbus-daemon/fedora-45-updates.html).
This is optional test-only tooling, not a Tide runtime dependency.

QML independent mode: `tests/run-independent-notification-client.sh` and
`tests/run-independent-notification-shell.sh` with `QS_BIN` pointing to the
isolated runtime. The former uses a synthetic receiver pipe; the latter
exercises the actual root with test-only software clipping and fake native CLI.
Normal root adapter and preference toggles remain regression requirements.


## Internal navigation / readable labels

```sh
ISLAND_INPUT_QML=navigation-interaction.qml ISLAND_PREVIEW_LOCALE=en_US.UTF-8 tests/run-input.sh
ISLAND_INPUT_QML=navigation-interaction.qml ISLAND_PREVIEW_LOCALE=vi_VN.UTF-8 ISLAND_PREVIEW_WIDTH=420 ISLAND_PREVIEW_HEIGHT=690 QT_SCALE_FACTOR=1.5 tests/run-input.sh
```

Synthetic actual QtTest checks overview label bounds/size, direct internal
routes, launcher Tab/Enter, picker origin-aware Back/Esc, explicit ↗
Wallhaven/device-settings handoffs and no implicit backend writes.

### Wallpaper directory fallback

Run `python3 tests/test_wallpaper_scan.py` and
`ISLAND_ADVERSARY_PHASES='wallpaper-default wallpaper' ./tests/run-adversary-backends.sh <output-directory>`.
The synthetic folder has five images; native empty keys, source precedence,
explicit apply/readback, stale source, current outside the directory, color
wallpaper and rejected symlink are covered. No real image contents or setters.

Wallpaper in-place readback/reorder regression: `tests/run-wallpaper-reconcile.sh`.
This native QtTest fixture verifies actual centered card path (not only
selected model index), immediate current-prepend rebase, rapid reversal,
repeated Apply, pending readback with later browse, stale/removed path,
shrinking model, same-order metadata glide, and reopen. All writes mocked.

Stable wallpaper catalog: `python3 tests/test_wallpaper_scan.py` and
`tests/run-wallpaper-order.sh` exercise alternating far-apart selections
(including synthetic qmr7or), actual QML view/service and fake native readback,
relative path ordering, rapid reversal, repeated Apply, mode/theme source,
real fixture add/removal, cap40 retention and exact setter count. No real
desktop wallpaper or theme changes.
