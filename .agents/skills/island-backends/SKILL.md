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

## Capture privacy

Noctalia 5.8's internal privacy PipeWire service has no public capture IPC.
Use Quickshell 0.3.2 Pipewire.nodes/linkGroups with PwObjectTracker on linked
relevant endpoints, 512 nodes/group bound each and 128 tracked bound. A linked
Stream/Input/Audio endpoint excluding node.link-group, node.passive and
stream.capture.sink true/1 matches native microphone semantics; video consumer
Stream/Input/Video with technical screen-source marker (KineticWE's
kwin-screencast- prefix included) is screen, otherwise Video/Source is camera.
Never infer capture from process presence, title or playback. Native graph link
presence also includes paused/muted streams; direct V4L2 and arbitrary
screen-name variants/custom regex filters are not claimed. No new driver,
daemon, media capture or polling. Missing/unready or overflowing graph fails
closed to no known resource. App identity is strictly application.name only,
normalized, stripped of unsafe control/bidi data by rejection, max 40 Unicode
characters and three distinct names/kind; only read for actual hovered and
verified unlocked overview. No logs, disk, titles, app process, contents or
status IPC. Dots must remain independent of Noctalia/Island DND and preview.

On relevant hover register only ScreenSaver ActiveChanged/NameOwnerChanged
with busctl monitor. Require successful BecomeMonitor acknowledgement before
fresh NameHasOwner and native `msg status` lock check (strict `locked:false`).
Unknown/failed/absent acknowledgement, ambiguous owner, malformed/delayed
status, graph loss, hover exit and lock disable identity; event/generation
fences discard stale responses. Use one-shot bounded queries, no background
poll or device/session mutation. Native lock owns secure layers; never
replicate a lockscreen or query private app metadata. Test private graph
and lock fixtures, not the user's live PipeWire/session bus.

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
  the existing control-center notifications tab in default mode (own history
  stays inside Island when independent mode is explicitly active). Internal
  navigation uses state/showMode, not the bridge. Native fallback buttons
  are explicitly marked ↗ and collapse only for their deliberate handoff.
  Other fallback intents:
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
base, global mode, global base, then native XDG Pictures default only if
all effective keys are empty. Match Noctalia's Pictures resolution
(XDG_PICTURES_DIR, bounded user-dirs.dirs, HOME/Pictures); never infer a
directory from the current image. While picker is visible it refreshes;
scan only the effective nonrecursive directory (40 paths, 4096 entries,
4-second helper timeout; reject broad implicit folders and directory/file
symlinks, no downloads). Invalid explicit directory does not select a
different fallback. The individually verified current wallpaper can remain
outside the directory, without scanning its parent. Sort directory entries by
path, never prepend the active wallpaper. Retain up to 40 verified displayed
same-directory paths across refresh/Apply, including a same-directory current
previously outside the cap; fill free slots deterministically. Outside-current
entry is a separate tail, and authority/output changes discard old catalog.
Validate selected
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

## Separate opt-in FDO notification receiver

Native read-only mode remains the default. Noctalia's
`notification.enable_daemon=false` detaches its D-Bus service during reload,
not the shell/core or internal notifications. The guarded controller is
responsible for explicit transactional handoff and release/handback;
the Python receiver never changes Noctalia settings. Do not confuse native
DND with bus ownership or independent DND.

Do not use Quickshell 0.3.2 NotificationServer for this mode: its
[server.cpp](https://github.com/quickshell-mirror/quickshell/blob/v0.3.2/src/services/notifications/server.cpp)
singleton outlives QML Loader, retries whenever the bus name becomes free,
and lacks sender identity in replacement/close/action handling. Its
notification implementation decodes image hints before QML policy.
Instead `independent_notification_server.py` uses already installed Python
Gio/GLib, confirms explicit opt-in environment, native daemon disabled,
no unsupported custom filter/monitor routing and exact NameHasOwner=false;
RequestName DO_NOT_QUEUE only, verify unique owner, no replacement or
auto-retry. Guard verifies exact child PID and parent. Lifetime is bound
to parent by Linux PR_SET_PDEATHSIG, plus stdin EOF and bus owner loss.
Never restore native daemon until independent process and FDO name have
both released; KDE Noctalia may request ReplaceExisting.

Core behavior: sender-specific IDs/replacement/close, one-second duplicate
window, default 6000ms/explicit expiry/permanent subject to active cap64,
six bounded action pairs, resident action remains active. Directed
NotificationClosed/ActionInvoked, action only by explicit UI choice and
current revision; no inline replies, URLs, image decoding, activation token
or sound support. Body sanitizer follows vendored Noctalia 5.8
StringUtils::sanitizeMarkup (only known FDO tags and five entities, one
pass); rendering remains PlainText. Do not interpret app icon/image path
or arbitrary hint variants. Use installed desktop entry identity and
redact explicit auth content/source. Payload above 1 MiB rejected. RAM
history max30 sanitized entries; low urgency/transient entries appear
only while active, auth messages excluded from history/UI. No history
migration, persistence, real message content fixtures or content logs.

Private child pipes only, JSON line object with generation, sequence and
DND epoch.
Receiver emits status {available,safeToShow,dnd} as a heartbeat, preview
{id,revision,previewEpoch,app,title,body,desktopEntry,verifiedIcon}, close
{id}, history {historyEpoch,entries} only on explicit request. Each row
includes revision, active and bounded action key/label pairs. Newest
history rows win under 60KiB serialized cap. Commands carry generation
and matching DND epoch; explicit op: preview(enabled,previewEpoch),
history(historyEpoch), dismiss(id,revision), invoke(id,revision,key),
dnd(enabled,dndEpoch), clear. DND changes require a strictly increasing
epoch; client invalidates both directions immediately and accepts only
matching status ACK and matching desired boolean before reopening gate.
Content-free historyChanged pulse follows actual visible-store/action
state changes, coalesced in receiver (50ms) and client (100ms).
Client requests fresh bounded snapshot only while history is open/safe;
closing cancels pending request and drops contents, stale generation/
DND/history epochs reject queued responses or pulses.
Reject stale generation/epochs/revisions, malformed/oversized lines;
bounded nonblocking output fails closed on stalled reader. No automatic
restart after unexpected receiver exit. Preview toggle doesn't transfer
ownership or discard history. Independent DND defaults off; no content
emitted while locked, lock unavailable or independent DND on, clear
preview immediately when observed unsafe. Lock uses bounded native status
samples (about 1s, fresh before explicit actions); a lock entirely
between samples cannot be detected. Native DND can remain on for internal
native popup suppression. Changing native filter/routing or daemon
setting exits receiver rather than competing. Native old history remains
Noctalia-owned, new independent messages aren't copied to it.
