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
command records the current daemon owner PID. Also record its unique
D-Bus owner name; both must remain unchanged through registration.

## Match the running KineticWE service's KDE cache

KGlobalAccelD is hosted by `kinetic-we`. A shell command may inherit
different XDG paths and locale from that process. Rebuilding the default
`~/.cache` database is not sufficient when the compositor uses
`~/.cache/kineticwe`. The entry may then exist on disk but have no live
shortcut registration.

Read only the relevant environment keys of the verified, same-user owner;
do not display the full process environment.

```sh
busctl --user --auto-start=no --timeout=2s call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetNameOwner s org.kde.kglobalaccel
pid=$(busctl --user --auto-start=no --timeout=2s call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s org.kde.kglobalaccel | awk '$1=="u" && $2~/^[0-9]+$/ {print $2}')
test -n "$pid"
python3 - "$pid" <<'PYENV'
import os, sys
from pathlib import Path
proc = Path("/proc") / sys.argv[1]
if proc.stat().st_uid != os.getuid():
    raise SystemExit("Unexpected service owner")
keys = {"HOME", "XDG_DATA_HOME", "XDG_DATA_DIRS", "XDG_CONFIG_HOME",
        "XDG_CONFIG_DIRS", "XDG_CACHE_HOME", "LANG", "LC_ALL",
        "LC_MESSAGES", "LANGUAGE"}
for item in (proc / "environ").read_bytes().split(b"\0"):
    key, sep, value = item.partition(b"=")
    if sep and key.decode(errors="replace") in keys:
        print(key.decode(), value.decode(errors="replace"), sep="=")
PYENV
```

Confirm that the entry's data home and data directories match the owner
(`XDG_DATA_HOME` defaults to `$HOME/.local/share` when unset). Use a cache
refresh command scoped to the owner's verified paths and locale, both
for install and rollback. Example for a KineticWE 0.2.3 en_US session
that has no `LC_ALL`, `LC_MESSAGES` or `LANGUAGE` override:

```sh
refresh_shortcut_cache() {
    env -u LC_ALL -u LC_MESSAGES -u LANGUAGE \
        XDG_CONFIG_HOME="$HOME/.config/kineticwe" \
        XDG_CACHE_HOME="$HOME/.cache/kineticwe" \
        LANG=en_US.UTF-8 kbuildsycoca6 --noincremental
}
```

Use the actual verified owner values, not the example if they differ;
match any present locale and XDG overrides as well. Do not export these
paths globally or modify the compositor's settings. If the owner or
its environment cannot be verified, use Kinetic Settings' native
Custom Commands UI instead. Cache regeneration does not require a
compositor or Noctalia restart.

## Create, register and verify

Render the entry from the actual managed checkout and validate it (do not
run with sudo). Use the verified cache function from the previous section.
Confirm again that all four keys are free, the owner is unchanged and no
same-named service entry exists in any other data directory immediately
before linking. The following creates just the user-level desktop file
and cannot overwrite an existing file:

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
# Repeat the read-only conflict and owner checks above before linking.
ln -T -- "$tmp" "$target"
refresh_shortcut_cache
```

Wait for up to a few seconds, and verify each key with the **running**
service. In JSON output `data[0]` must contain exactly one row:
action at index 0 matching the table, component at index 2
`local.tide.IslandShortcuts.desktop`, active keys at index 6
`[code]`. The daemon unique owner and PID must be unchanged. Verify all
four exact rows; a successful cache command alone is not registration.
On timeout, conflict or readback mismatch, roll back only the newly
created entry rather than restarting or replacing the service.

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
the generated entry for this checkout, then refresh the same verified
owner-matched KDE cache. In a new terminal, repeat the owner/XDG/locale
checks and define `refresh_shortcut_cache` again. If this is an immediate
failed install, also verify the file identity has not changed since linking.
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
    refresh_shortcut_cache
else
    echo "Entry absent or changed; leave it untouched."
fi
```

Recheck the four live key registrations with the JSON query above.
There must be no action owned by `local.tide.IslandShortcuts.desktop`;
another user's later assignment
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
private daemon. These isolated tests did not perform a live registration,
global keypress, compositor restart, Noctalia write or actual Tide page
action.

Separate approved live Fedora 45 / KineticWE 0.2.3 / Noctalia-kwe 5.8.0
registration on published Tide `766951b`: all four chords initially
reported available with no active owners. The first installation using
the invoking shell's default KDE cache returned no exact live registration;
only the newly created identical entry was removed and all four own
actions were confirmed absent. Read-only inspection showed the running
`kinetic-we` had its own KWE config/cache paths and en_US locale while the
invoking shell used the default cache and C.UTF-8. No service was restarted.

The authorized retry used the same atomic, no-overwrite hidden entry
with owner-matched cache/locale for the refresh. Running KGlobalAccel
readback confirmed **4/4** exact rows (the component/action/key codes in
the table) with unchanged unique owner/PID/process identity. No stock
binding was replaced, no Noctalia settings or notification mode were
changed, and no physical or simulated host keypress was performed.
Actual user keypress/visual Tide page behavior remains a separate native
acceptance step. This is not an automatic install on other systems.

References: KDE KGlobalAccelD v6.8.4
[`globalshortcutsregistry.cpp`](https://github.com/KDE/kglobalacceld/blob/v6.8.4/src/globalshortcutsregistry.cpp)
and
[`kserviceactioncomponent.cpp`](https://github.com/KDE/kglobalacceld/blob/v6.8.4/src/kserviceactioncomponent.cpp).
