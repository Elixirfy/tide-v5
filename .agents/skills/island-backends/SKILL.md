---
name: island-backends
description: Modify Tide Island's KineticWE, Noctalia, device, wallpaper, palette, launcher, notification or system-action integrations safely using verified backend contracts.
---

# Island backend integration and safety

Target Fedora/KineticWE (KWin fork), Noctalia-kwe 5.8 and Quickshell
0.3.2. Keep Noctalia alive for notification history, clipboard, launcher,
Wallhaven Floating, lockscreen, session/polkit, and Tide rollback. No
Hyprland imports, competing notification server or arbitrary shell
commands. Keep disabled/unavailable states truthful. Read real files/
service APIs needed for the task, not unrelated settings or credentials.

## Existing backends

- KWin: `org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager`
  properties desktops/current, writable current UUID. Read introspection/
  GetAll via busctl; event-driven owner/desktop signals, coalesced snapshots
  and latest switch intent. Don't rebuild repeater just for current change
  or hard-code UUIDs; empty desktops must be selectable. Reject malformed,
  empty or duplicate topology and a removed queued target. Check pinned windows
  separately, not as a workspace widget bug.
- MPRIS media, PipeWire sink/source, UPower battery, NetworkManager Wi-Fi,
  Bluetooth adapter. Backlight reads sysfs/uevent only if real device
  exists; write through verified brightnessctl or Noctalia connector IPC.
  On missing capability don't invent device values. No Wi-Fi credentials/
  scans or competing secret agent.
- Night Light: read KWin NightLight; discover registered Toggle Night Color
  shortcut/signature and actual state before enabling action. Re-read after
  toggle; don't install gamma daemon or modify KWin settings.
- NoctaliaBridge allowlist issues fixed argv, coalesces latest panel intent
  and rejects unknown. Wallhaven uses `panel-toggle noctalia/wallhaven:browser`
  with user's existing Floating/auto settings. Notifications/history go to
  the existing control-center notifications tab. Other fallback intents:
  wallpaper/launcher/calculator/clipboard/settings/session/network/audio/
  power/bluetooth/theme. Confirm installed `noctalia-kwe msg --help` before
  changing syntax; queued request or exit 0 alone is not proof of success.
  Confirm native `ok` for documented mutations/handoffs and read status after
  setters, including a fresh configured-mode read after overlapping queries.

## Explicit actions and local previews

Use product's own verified commands; no remote data or config mutation for
rendering/previews. Power lock is explicit, suspend/logout/reboot/shutdown
require a second confirmation, allowlist and no auto-retry. Opening a power
page or an IPC mode must never execute a power action. Screenshot opens
Spectacle selector if installed or Noctalia screencopy-capable selector;
doesn't automatically capture, and selector success isn't a saved image.

Launcher uses Quickshell DesktopEntries, execute only selected valid,
visible app entry. Terminal-required entry hands off to Noctalia, not a
guessed terminal. Calculator parses bounded arithmetic (no eval, Function
or shell); preserve precedence, finite-result and complexity checks.

WallpaperService reads resolved dark/light (not configured auto), current
wallpaper and effective directory by exact output: monitor mode, monitor
base, global mode, global base. While picker is visible it refreshes;
scans only configured nonrecursive directory (limit count, no unrelated
Pictures scan, symlink/alias rejected, no downloads); validate selected
model path, readable regular file and output again immediately before applying.
Reject paths with repeated spaces that native IPC normalizes, rather than
select another file; require acknowledgement and actual readback. Keep local
image preview and lazy thumbnails, no theme/wallpaper write until user
commits. PaletteChooserService reads actual source/preset/mode; built-in
swatches from attributed Noctalia v5.8 source. Wallpaper palette JSON
generation on already-chosen local file is time/size bounded; not a
persisted scheme write. Selection of Wallpaper retains actual generator.
Use live generated palette roles; no fake swatches if unavailable. Show
wallpaper art only for the matching verified source; a failed generation
can retry on deliberate reopen/refresh, not on every idle poll.
Color-scheme-set/theme-mode-set/wallpaper-set only on explicit commit
(Enter/Apply), then read back. Noctalia owns the effective wallpaper/
theme source; on external updates refresh effective source, palette and
current selection even while the Island is open. Never apply simply
because keyboard focus, scroll or model index changes. A wallpaper
favorite may override the active scheme: configured generator and
effective source are not interchangeable. Retain configured wallpaper
generator on selecting Wallpaper, show actual effective source after
readback, do not silently clear favorite or overwrite an external change.
Local preview fades/cancel restores current live roles without a write.

## Notification preview (not a daemon)

Control Center switch controls Island previews only. NotificationPreference
is the single effective gate shared by UI/state/worker and writes only a
strict bool to Quickshell per-shell state (bounded nofollow helper, atomic
replace/readback, serialized latest intent; no idle process).
Config hard-off overrides preference; wait for initial read, default on
only for missing state/config allows; malformed/unreadable fail closed.
Disable immediately clears preview, stops helper/retry; rapid re-enable
waits for old worker exit, new generation/fresh baseline. No native DND,
filter/history/notification config changes.

Noctalia v5.8 implements read-only
`org.freedesktop.Notifications.GetNotifications` active snapshots
([source](https://github.com/noctalia-dev/noctalia/blob/v5.8.0/src/dbus/notification/notification_service.cpp),
[toast policy](https://docs.noctalia.dev/noctalia/v5.8.0/services/notifications/)).
No public arrival signal; NotificationClosed is directed to the sender.
Use the single Python/GIO connection and existing ~1s snapshot cadence,
not bus monitoring/history. Busctl only when GIO import absent, never to
bypass a transport denial. Pin unique owner and verify it across gate
queries; restart/change means new baseline, no backlog replay.

Verify identity/version, unlocked, DND off, daemon enabled, empty
filter/blacklist, unrestricted routing and explicit show_app_name.
Track IDs alone; access summary/body only for newest eligible fresh ID
after fresh gate and re-sample the same owner so a close/replacement while
that gate runs cannot replay stale text. Generation, sequence and fresh
baseline fence helper output; suppress duplicate active ID after dismissal. Close/replacement
clears on next snapshot; detect stalled worker via content-free lease.
Use native processed summary/body without a second HTML/entity parser:
literal unknown angle text and links remain inert PlainText. Bound input,
compact whitespace, remove controls/bidi, redact explicit auth-code/password
context and exclude auth app/category/desktop entry. Native manager handles
filter/duplicate/expiry; category is policy metadata, not a media/sender
classifier. The API omits imageData, internal preview, origin/sender,
iconIsAppIcon and effective toast dispatch. History grouping is separate. Title-only and native media description are valid; do not extract
images or invent sender/attachment. Never expose content in status/logs,
files, history or telemetry. One current preview only.

Icon: resolve exact installed DesktopEntry or unique exact local app
name, not notification icon/image/path. Use its local theme token or
canonical regular bounded PNG/SVG in trusted XDG icon roots, verified
from exact installed desktop file and matched by QML; no remote refs.
Otherwise bell. Icon is a hint, not sender authentication.
show_app_name=false hides accessibility app label. No visible app name.

Gate on arrival + active ~1s, slower idle/backoff. Safe/available false,
lease expiry, close, explicit panel, collapse, dismiss or TTL clears
preview. Existing Noctalia toast may coexist; never seize daemon,
hide native toast, close native notification or invoke its actions
automatically. Click only opens existing Noctalia notification history with idempotent `panel-open control-center notifications`.
Cloud tests use synthetic snapshots/packets only; no user notifications.

See [test-release](../island-test-release/SKILL.md) for fixture isolation
and real KineticWE acceptance gate. Retain short critical safety comments
adjacent to sensitive commands; detailed reasons live here.

## Runtime bar supervisor

`check` is read-only: known version family, `config validate`, effective
bar table, KWin owner/GetAll schema, no matching QS instance. Activation
requires one output/one visible enabled static bar, no conflicting monitor
visibility/reserve overrides. Unknown contracts leave native bar unchanged.
`bar-hide`/`bar-show` are runtime-only IPC; never config-set/reload or reset
theme. Optional device/plugin failures degrade controls, not entire bar.

Keep PID/start/argv identity and pidfd signaling, per-display locks,
mandatory pre-hide recovery journal, gated child launch, and pipe-blocked
sentinel. The bounded hide worker holds the recovery barriers until IPC
quiesces; bind its mutating subprocess to worker death. Restore native
first, verify, then stop only owned child. Metadata loss: native show is
safer than signaling unknown PID. On live dependency replacement/KWin
owner changes, restore then validate; reactivation only by explicit user
start, no restart core/autostart. Slow health/config checks, bounded IPC
and recovery backoff, no busy polling. Roll back before updating the
running checkout; recheck contracts against installed versions on explicit
start. See [official v5.8 bar IPC](https://docs.noctalia.dev/noctalia/v5.8.0/ipc/surfaces/)
and [configuration validation](https://docs.noctalia.dev/noctalia/v5.8.0/configuration/).
