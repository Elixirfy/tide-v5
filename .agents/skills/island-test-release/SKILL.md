---
name: island-test-release
description: Verify or package Tide Island changes using native QML/state/backend/input tests, performance evidence, isolated fixtures, and a controlled KineticWE trial with Tide rollback.
---

# Testing and release

Before changing production, record the exact source used for the test.
Separate development copy from installed `~/.config/quickshell/island`;
no autostart, sudo, compositor restart or Tide hide merely to test a page.
Root AGENTS and other skills define invariants. Before commit/push, apply
[documentation discipline](../documentation-discipline/SKILL.md) in the
same change; link exact test evidence and state what remains unverified.

Capture privacy regression: `node tests/privacy-graph-test.cjs`, then
`ISLAND_TEST_PRIVACY_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .`
for en_US and compact scaled vi_VN. Synthetic endpoints, native lock-status
fixture and narrow synthetic busctl monitor fixture; never run against the
user's actual capture graph. Check connected/unlinked/excluded/denied and mixed
resources, timer cue, active-only width/rows, accessible contrast, hover and
DND independence, lock/owner/monitor acknowledgement loss, stale replies,
fixed reserve/mask, no identity in status. Matching-runtime actual PipeWire
validation must use private synthetic graph/daemon without host devices or
session bus. Unverified runtime/platform behavior remains explicit.

## Cloud verification

Use actual Quickshell binary matching Qt if available. Default test harness
uses qs; set QS_BIN=/absolute/path/to/qs for selected runner. Run the small
relevant suite for the change, serially if AppImage ABI/concurrency flakes:

```sh
tests/run-state.sh
python3 tests/test_supervisor.py
tests/run-shell-adapter.sh .
tests/offscreen.sh /path/to/qs
ISLAND_TEST_APPEARANCE_ONLY=1 tests/offscreen.sh /path/to/qs
tests/theme-test.sh /path/to/qs
tests/scheme-test.sh /path/to/qs
tests/run-notifications.sh
tests/run-notification-expiry.sh
python3 tests/test_notification_preference.py
QS_BIN=qs tests/notification-toggle-fixture/run-preference.sh . /tmp/island-toggle-pref
QS_BIN=qs tests/notification-toggle-fixture/run-service-toggle.sh . /tmp/island-toggle-worker
QS_BIN=qs tests/run-notification-toggle-ui.sh /tmp/island-toggle-ui
python3 tests/test_chaos.py
QS_BIN=qs tests/run-adversary-backends.sh /tmp/island-backend-adversary
QS_BIN=qs tests/run-adversary-ui.sh /tmp/island-ui-adversary
tests/palette-retry-test.sh "${QS_BIN:-qs}"
tests/run-launcher-catalog.sh
tests/run-adversarial-input.sh /tmp/island-input-adversary
ISLAND_PREVIEW_QML=optimization-regression.qml tests/input/render-preview.sh . /tmp/island-optimization
node tests/calculator-test.cjs
ISLAND_PREVIEW_LOCALE=en_US.UTF-8 tests/run-input.sh
ISLAND_PREVIEW_LOCALE=vi_VN.UTF-8 tests/run-input.sh

# Optional picker-specific QtTest and edge-gradient pixel checks:
ISLAND_PREVIEW_QML=theme-keyboard.qml tests/input/render-preview.sh . /tmp/island-keys
ISLAND_PREVIEW_QML=theme-opacity.qml tests/input/render-preview.sh . /tmp/island-theme-edge
python3 tests/input/verify-theme-opacity.py /tmp/island-theme-edge
ISLAND_PREVIEW_QML=wallpaper-opacity.qml tests/input/render-preview.sh . /tmp/island-wall-edge
python3 tests/input/verify-wallpaper-opacity.py /tmp/island-wall-edge
ISLAND_PREVIEW_QML=picker-geometry.qml tests/input/render-preview.sh . /tmp/island-geometry
python3 tests/input/check-carousel-continuity.py /tmp/island-geometry/render.log
ISLAND_PREVIEW_QML=picker-cadence-audit.qml tests/input/render-preview.sh . /tmp/island-cadence
ISLAND_PREVIEW_QML=picker-cardinality-audit.qml tests/input/render-preview.sh . /tmp/island-cardinality
```

Input: native QtTest with actual component QML, synthetic desktop entries/
hardware, real accessibility labels and key/mouse events in local scene.
Optional `tests/input/render-preview.sh <source> <output>` with locale,
QS_BIN and optional ISLAND_PREVIEW_QML=locale-format.qml or motion.qml;
verify-preview.py / verify-locale.py check frames/locale; motion-preview
can encode FFmpeg clips separately if installed. For native picker VFR,
`ISLAND_PREVIEW_WIDTH=960 ISLAND_PREVIEW_HEIGHT=540 tests/input/rich-picker-motion-run.sh . /tmp/island-vfr`
requires FFmpeg and Pillow; verifies encoded count/timestamps match actual
QML samples, no frame interpolation. Only temporary offscreen render
substitutes shader clip. No production changes to get a screenshot.

Fixtures are test-scoped PATH/HOME/run/XDG dirs; dedicated scheme-bin and
bin executables are not production. Appearance tests check argv/readback
of fake CLI, never actual suspend/reboot/logout/theme/wallpaper. Python
notification tests use distro Python/GIO when available; helper QML
test uses synthetic packets. No real notification contents in tests.
Notification regressions cover active owner/ID, close/replacement,
lock/DND, malformed/oversized packets, lease expiry, explicit auth
redaction, Unicode/markup, exact icon validation, no visible app label,
bounded width, and no content in shell status. Use `tests/run-notifications.sh`,
`tests/run-state.sh`, `tests/run-shell-adapter.sh .`, and bilingual
`tests/run-input.sh`; verify independent display TTL and stale lease expiry (no metadata ring). Preview render
uses synthetic text/icons only.

Cloud AF_UNIX blocked → no actual Wayland PanelWindow, Quickshell socket
or session D-Bus. Production entry may fail "No PanelWindow backend
loaded"; shell adapter replaces this window only with FloatingWindow,
checks typed IPC function bodies/shape/reserve/mask bindings, not real
IPC delivery or click-through. Software offscreen shader fallback is
test-only; if native adapter crashes in this ABI-mismatched environment,
preserve failure logs and use `ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .`
for root geometry/status/fixture checks, not actual native GPU clip/input
proof. When full page traversal still crashes, the narrower
`ISLAND_TEST_NOTIFICATION_ONLY=1 ISLAND_TEST_SOFTWARE_CLIP=1 tests/run-shell-adapter.sh .`
checks notification root/status/reserve/handoff only; never label it as
a full adapter pass. Don't claim rounded shader clipping or physical FPS verified.
AppImage may warn Qt ABI mismatch (build 6.12.0 vs runtime 6.12.1);
report native crashes, rerun serially, don't hide failures. Record exact
tested version/hash/results and limitations in VERIFICATION.md.

For animation, separate no-capture Qt AnimationDriver/callback cadence
from expensive screenshot/encoding. Cold launcher previously 320ms first
callback; prewarm+coalesced model reduced fixture to ~18ms (one early
startup 42ms gap). This is callback timing, not a guaranteed real 60 FPS.
Compare paired uninstrumented time and PSS separately; a churn reduction
is not a measured RAM saving.
Test fast reversals, no duplicate clock/surface, static reserve, input
region, and visible effect of interaction. For comment-only changes
review diff and preserve all non-comment lines/tokens; keep pragma, license,
attribution, safety notes and string literals. No naive regex over code.

## Clean source release

Build archive from explicit source allowlist: shell.qml, state_test.qml,
config/components/state/services, scripts/tide-island, scripts/tide-launch, AGENTS.md, README.md,
VERIFICATION.md, per-module AGENTS.md, test harnesses + small synthetic fixture inputs, and the
user-requested project-local `.agents/skills/*/SKILL.md`. No global Codex
skills, session notes, actual wallpaper, credentials, logs, cache/run/
.test-* dirs, compiled .pyc, AppImage, Qt/font packages or upstream source
dump. Check hashes against frozen production manifest and any captured
preview candidate; verify safe tar paths/size, then upload the clean
named artifact. Superseded archive must not be presented as latest.

## Real Fedora trial (user approval required)

1. Keep Noctalia and Tide/Accordion visible. Run candidate foreground from
   separate extracted directory with qs -p P, observe no QML/import/binding
   errors; IPC ready/status must actually work. If overlap, use temporary
   reserveSpace=false in preview copy. Avoid double instances.
2. Check pointer/keyboard focus, Escape, click-through outside pill even
   during morph, reserve invariant with tiled app, empty desktop selection
   from shortcut and pill and correct active marker. Check media/backlight
   etc with real devices; DND/lock/safety notification gate and a synthetic
   arrival only after approval; verify Wallhaven Floating and history with
   Tide still visible. Never read or log private notification contents.
   Do not test irreversible system power actions.
3. Only after user's acceptance consider switching bar using
   `scripts/tide-island check` and `start`. Verify `status`, crash/fallback
   behavior without killing real core services, and `--rollback`. If a local toggle script already exists, verify it targets exactly
   `~/.config/quickshell/island`, not preview path. Personal toggle
   scripts are not included here. Back up old config;
   validate script, readiness/rollback and crash recovery before hiding.
   Noctalia continues running. No autostart unless requested. Before
   updating an active checkout, rollback and confirm the native bar;
   then update, preview, check, and explicitly start again. For updates
   after initial installation, controller `update` reuses these rollback
   and compatibility gates. Explicit external `tide-launch` invocation
   performs guarded update then start; no start on update failure.
4. Rollback: `scripts/tide-island --rollback`; if IPC/state loss prevents
   recovery, `noctalia-kwe msg bar-show` and confirm `barVisible:true` before
   terminating an exact manually started config instance
   (Ctrl+C/qs kill -p P), or local installed toggle script --rollback if available. Never broad pkill
   or compositor restart; keep old Tide/Accordion and Wallhaven settings.

For updater or startup-interface changes, run `python3 tests/test_update.py`
(real local Git, synthetic desktop) and `python3 tests/test_launch.py`
(external wrapper and synthetic controller replacement). Test no-op with
active Island, successful fast-forward and fresh startup, failure and
fallback. Keep launcher path and update/start exit semantics stable;
document changes in README/VERIFICATION and relevant AGENTS/skills in
the same commit. Report native validation separately from fixture tests.

For internal shortcut routing, run `python3 tests/test_open_page.py`:
verify exact owned PID routing, inactive/stale/locked/busy refusal and no
native fallback. Keep `open-page` idempotent; bindings are opt-in.
Run `python3 tests/test_shortcut_desktop.py` for renderer-only desktop entry;
see scripts/SHORTCUTS.md for private KGlobalAccelD fixture vs real acceptance.
Run `ISLAND_INPUT_QML=navigation-interaction.qml tests/run-input.sh`
in EN and compact VI for direct navigation, label fit and actual Tab/Enter.

Independent notifications: run core and GLib protocol tests, client/root offscreen
fixtures, handoff and legacy supervisor/chaos/update tests. Run real D-Bus integration
only in the dedicated synthetic temporary bus (native Fedora private bus accepted;
never desktop bus). Verify no late queued claim after competitor exits, exact owner
PID, directed action/close, lock/history/EOF and guard/receiver kill fallback. A
private-bus pass is not native Wayland UX/handback proof. Keep README and verification
current and preserve the stable launcher protocol.


Autostart relogin regression: `python3 tests/test_autostart.py` must include
old-session recovery overlapping login, bounded pending timeout, ambiguous
stamp refusal, current-session race, cancellation and generation-bound stop.
Independent exact candidate QA is separate from actual login acceptance.
Do not force a logout to prove the next login.
