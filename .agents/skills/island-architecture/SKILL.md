---
name: island-architecture
description: Extend or refactor Tide Island's QML pages, state machine, configuration, services or IPC while preserving its single-window architecture.
---

# Island architecture

Read `shell.qml`, `state/IslandState.qml`, `components/IslandShell.qml`
and only the relevant view/service before editing.

## Ownership map

- Shell: one ShellRoot/PanelWindow, output selection, Region mask,
  keyboard policy, service construction, typed `IpcHandler`, delayed
  handoff to Noctalia.
- Config: `Config.qml` output, notch, timing, reserve, notification
  permission; `Theme.qml` geometry/animation tokens + live colors;
  `I18n.qml` session locale and localized text/formatting.
- State: only baseMode, mode, pointer/pin, explicit panel-entry grace,
  transient OSD/notification, and handoff flag/timers. No view-owned
  competing mode, no hidden duplicate popups.
- Views: `IslandShell` hosts one ClippingRectangle + one ClockLabel;
  overview, control center, workspace/launcher/calculator, calendar,
  timer, power/theme/wallpaper, OSD, notification. Components render
  state/services and emit user intents.
- Services: KWinWorkspaces, Media/Audio/Brightness/Battery/Network,
  Countdown, NoctaliaBridge (incl. WallpaperService, PaletteChooser,
  KineticNightLight), NotificationService + notification_probe.py.
  See [island-backends](../island-backends/SKILL.md) for contracts.

- Capture privacy: PrivacyService/PrivacyCaptureModel share the existing
  PipeWire singleton and derive active kinds from bounded linked endpoints.
  PrivacyHoverGate is active only during expanded pointer hover with capture,
  verifies native unlock independently of notification mode/DND, and supplies
  transient, sanitized names to the existing single IslandShell overview.
  Active-only dot width and overview height change inside the unchanged
  envelope and exclusive zone; no separate privacy window/base mode or IPC.

## Geometry and mode contract

Top layer Overlay, output selected by Config.monitor or first available,
transparent entire surface except masked pill. Envelope is Theme.maxHeight
clamped to output height; never resize it per mode. Reserve formula
`Theme.edgeGap + Theme.heightFor("collapsed",false,false) + max(0,Config.windowGap)`
(default 42 logical px: pill bottom 40 + clearance 2) independent of mode,
services and morph. KineticWE tiling gaps are separate. If reserveSpace
false, reserve 0, ExclusionMode.Ignore. reservePanelSpace is legacy,
not a second dynamic-reserve control.

Base modes: collapsed, peek, expanded, controlCenter, calendar, timer,
workspacePicker, launcher, power, theme, wallpaper. Transients: osd,
notification; never admit them to showMode as base modes. Choose
page target dimensions in Theme, clamp to available width/height,
mount a view under the same clipping shell, and use state.show/toggle
instead of another Window or local state machine. Update mask via
existing item binding, not new fullscreen MouseArea or Region.

Keep the visual content at target size during morph; the outer clip
animates and reveals pages. Maintain one ClockLabel, animate its progress,
position and font, do not create matching clocks with overlapping opacity.
Notification width uses bounded intrinsic TextMetrics; fixed height and
reserve. State owns current preview strings only; status exposes booleans
and geometry, never app/title/body/icon.

## Typed IPC

Check actual instance: `qs -p "$P" ipc show`, where P is absolute config
directory. Existing stable API:

- ready, status (JSON geometry, reservedTop, base/mode, workspace, timer,
  service capability flags; no notification content).
- toggleExpanded, toggleControlCenter, toggleCalendar, toggleTimer,
  toggleWorkspacePicker, toggleLauncher, togglePower, toggleThemePage,
  toggleWallpaperPicker. Toggle opens a page, never applies power/theme.
- showMode(baseMode), dismiss, togglePinned, triggerOsd,
  previewOsd(kind, percent, muted) (visual-only), switchWorkspace(index1based).
- openWallpaper/openWallhaven (external Noctalia fallback),
  openPanel(allowedIntent) (true means queued, not external success).

ready() is used by the existing toggle script to authorize bar hiding:
keep its exact visible-backing-window semantics. When adding/changing
an IPC entry, preserve existing method names/signatures and update
state test + shell adapter; keep any user-facing system action explicit.

## Maintenance

Use the state test for priority/timer regression, native shell adapter for
geometry/IPC and input suite for component behavior; see
[island-test-release](../island-test-release/SKILL.md). Keep code comments
short (explain why, not what); required pragmas and safety comments stay.

## Managed activation

Use `scripts/tide-island` for bar replacement, direct `qs -p` for
preview only. IPC `status` includes protocol 1, `ready`, output count,
screen/geometry/reserve and mandatory workspace status; keep that contract
backwards compatible. See island-backends for transactional failover.
The stable external `tide-launch` wrapper (installed outside the Git
checkout) invokes `scripts/tide-island update` then starts the freshly
resolved controller at the exact same path only after successful update.
Preserve filename and CLI semantics so old wrappers need not be replaced.
For optional global shortcuts use controller `open-page search|wallpaper|theme|control|overview`.
It dispatches existing typed showMode to the verified managed PID only,
never launching or applying system actions. Do not bind legacy openWallpaper.
Keep this skill and module docs consistent with current architecture.

Keep app index prewarm and coalesced updates; while app browsing, tokenize
once per query, preserve collator ordering (including ties), and release
hidden search models. Calendar cells depend on the local day, not each
minute. Compare ordered wallpaper paths before allocating replacement
models; retain visual identity and thumbnail quality.

Independent notification mode is gated explicit startup, separate from the default
read-only Noctalia integration. Noctalia core/palette/wallpaper and lock gate remain
required. The parent-bound Gio receiver claims only a free FDO name with no queue
or replacement. Guard restores the native bar, not native daemon configuration.
Manual handback after receiver exit and unowned name avoids replacement races;
ordinary launcher/update must not implicitly transition out of independent mode.
