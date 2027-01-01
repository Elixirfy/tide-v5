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
  or hard-code UUIDs; empty desktops must be selectable. Check pinned windows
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
  changing syntax; queued request isn't proof of success.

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

WallpaperService reads effective config for selected output/current file,
scans only configured nonrecursive directory (limit count, no unrelated
Pictures scan, symlink/alias rejected, no downloads); validate selected
model path, readable regular file and output before applying. Keep local
image preview and lazy thumbnails, no theme/wallpaper write until user
commits. PaletteChooserService reads actual source/preset/mode; built-in
swatches from attributed Noctalia v5.8 source. Wallpaper palette JSON
generation on already-chosen local file is time/size bounded; not a
persisted scheme write. Selection of Wallpaper retains actual generator.
Use live generated palette roles; no fake swatches if unavailable.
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

## Notification cue (not a daemon)

Noctalia v5.8 registers nonstandard read-only
`org.freedesktop.Notifications.GetNotifications` active snapshot API
([source](https://github.com/noctalia-dev/noctalia/blob/v5.8.0/src/dbus/notification/notification_service.cpp)).
No active-arrival signal; don't intercept bus traffic or read encrypted
history. NotificationService launches system Python helper, persistent
GIO session connection; busctl fallback only if GIO import absent, not
to bypass permission failure. Verify Noctalia identity/version, unlocked,
DND off, daemon enabled, no filter/blacklist/restrictive monitor routing,
show_app_name policy, then diff IDs (~1s). Baseline on startup/recovery
means no backlog replay; very short/same-ID replacements may be missed.
Bound response/rows/labels/recent; inspect only ID/app/category, discard
title/body/actions/images, filter auth/password apps. Only generic app
indicator allowed (or empty app when policy). Not in status IPC/logs/disk.

Gate immediately per arrival and ~1s during banner safety window;
slow idle gate/backoff, stop active query while unsafe. Config
enableNotificationIsland gates worker; available/safeToShow false or
unsafe clears visible notification. No lock overlay, no DND bypass,
no personal content logs. Existing Noctalia toast may coexist; don't
disable it or steal daemon. Cloud tests use synthetic snapshots and
helper packets, not user notifications.

See [test-release](../island-test-release/SKILL.md) for fixture isolation
and real KineticWE acceptance gate. Retain short critical safety comments
adjacent to sensitive commands; detailed reasons live here.
