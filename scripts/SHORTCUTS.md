# Optional KDE/KineticWE global shortcuts

`tide-shortcuts` renders a user-level KDE desktop service entry to stdout
only. It never installs, binds keys, starts Tide or changes Noctalia;
run it from the actual managed checkout after updating. It targets
the exact absolute controller path and refuses unsafe path syntax.
The entry is hidden from app searches (`NoDisplay=true`); it is not
an autostart or a resident process.

| Key | Page | Qt combined key code | Action |
|---|---|---:|---|
| Meta+Alt+Space | Search | 402653216 | _launch |
| Meta+Alt+W | Wallpaper | 402653271 | Wallpaper |
| Meta+Alt+T | Theme | 402653268 | Theme |
| Meta+Alt+C | Control Center | 402653251 | Control |

## Install only if explicitly wanted, after Tide update

Do not install if any requested shortcut is already assigned. Do not
overwrite an existing desktop entry, even from a different checkout.
For each code, the running KGlobalAccel service must report true for
`isGlobalShortcutAvailable` and no rows for `getGlobalShortcutsByKey`:

```sh
for code in 402653216 402653271 402653268 402653251; do
    busctl --user --auto-start=no --timeout=2s call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel isGlobalShortcutAvailable is "$code" ''
    busctl --user --auto-start=no --timeout=2s call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel getGlobalShortcutsByKey i "$code"
done
busctl --user --auto-start=no --timeout=2s call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s org.kde.kglobalaccel
```

Expected preflight per key: `b true` and `a(ssssssaiai) 0`. The last
command records the current daemon owner PID.

Render the entry from the actual checkout and validate it (do not run
with sudo). The following creates just the user-level desktop file and
does not overwrite an existing file:

```sh
set -eu
data=${XDG_DATA_HOME:-"$HOME/.local/share"}
target="$data/applications/local.tide.IslandShortcuts.desktop"
test -d "$data" && test -d "$data/applications"
test ! -e "$target" && test ! -L "$target"
tmp=$(mktemp "$data/tide-shortcuts.XXXXXX.desktop")
trap 'rm -f -- "$tmp"' EXIT
./scripts/tide-shortcuts > "$tmp"
desktop-file-validate "$tmp"
ln -T -- "$tmp" "$target"
kbuildsycoca6 --noincremental
```

Wait for up to a few seconds, and verify each key with the **running**
service. In JSON output `data[0]` must contain exactly one row:
action at index 0 matching the table, component at index 2
`local.tide.IslandShortcuts.desktop`, active keys at index 6
`[code]`. The daemon owner PID must be unchanged.

```sh
for code in 402653216 402653271 402653268 402653251; do
    busctl --user --auto-start=no --json=short --timeout=2s call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel getGlobalShortcutsByKey i "$code"
done
```

A user keypress in an active managed Island is the final real-session
check. If Tide is stopped or unverified, the command fails closed
rather than opening a native panel or starting Tide.

## Revert or failure recovery

Delete only the just-installed entry if its bytes are still exactly
the generated entry for this checkout, then refresh the KDE cache.
Never remove unrelated files, overwrite another binding, modify
`kglobalshortcutsrc`, restart KWin/Noctalia or enable autostart.

```sh
data=${XDG_DATA_HOME:-"$HOME/.local/share"}
target="$data/applications/local.tide.IslandShortcuts.desktop"
tmp=$(mktemp "$data/tide-shortcuts.XXXXXX.desktop")
trap 'rm -f -- "$tmp"' EXIT
./scripts/tide-shortcuts > "$tmp"
if [ -f "$target" ] && [ ! -L "$target" ] && cmp -s "$tmp" "$target"; then
    rm -- "$target"
    kbuildsycoca6 --noincremental
else
    echo "Entry absent or changed; leave it untouched."
fi
```

Recheck the four key registrations. There must be no action owned by
`local.tide.IslandShortcuts.desktop`; another user's later assignment
should be left intact. The native Kinetic Settings GUI (`noctalia-kwe msg
kinetic-settings-open`, Keybinds → Add Custom Command… → Add → assign
shortcut → Apply) is the fallback; do not use both mechanisms for the same
keys. Raw edits to `custom-keybinds.kwe` followed by `keybinds-import` do not
load new in-memory command definitions.

## Verification

Actual Fedora installed KGlobalAccelD 6.8.4 + Qt 6.12.1, standalone
application linked to the real library in bwrap-isolated HOME,
XDG directories, /run, D-Bus broker and synthetic service. The visible
entry form passed 11/11 registration, four synthetic dispatches,
repeated cache refresh, unchanged daemon identity and removal. The
hidden entry form (`NoDisplay=true`) passed 8/8 including four exact
synthetic Exec commands and removal. The initial test harness
auto-quit after the first successful Exec (exit code 0); disabling
the standalone QApplication last-window and quit-lock auto-quit
resolved this, and all four dispatches completed with the same
private daemon. No native desktop binding, global keypress, compositor
restart, Noctalia write or actual Tide page action was performed.

References: KDE KGlobalAccelD v6.8.4
[`globalshortcutsregistry.cpp`](https://github.com/KDE/kglobalacceld/blob/v6.8.4/src/globalshortcutsregistry.cpp)
and
[`kserviceactioncomponent.cpp`](https://github.com/KDE/kglobalacceld/blob/v6.8.4/src/kserviceactioncomponent.cpp).
