#!/bin/sh
set -eu
fixture=$(CDPATH="" cd -- "$(dirname -- "$0")" && pwd)
source=${1:-"$fixture/.."}
qs=${QS_BIN:-qs}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
for d in home run config cache data state project empty;do mkdir -p "$work/$d";done
chmod 700 "$work/run"
cp -a "$source/components" "$source/config" "$source/state" "$work/project/"
cp "$fixture/launcher-catalog.qml" "$work/project/shell.qml"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state" XDG_DATA_DIRS="$work/empty" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-bus" QT_NO_XDG_DESKTOP_PORTAL=1
unset DISPLAY WAYLAND_DISPLAY
timeout 10s "$qs" -p "$work/project" --no-color > "$work/test.log" 2>&1 || { cat "$work/test.log"; exit 1; }
cat "$work/test.log"
grep -q "QA_LAUNCHER_COMPLETE failures=0" "$work/test.log"
if grep -Eq "\b(FAIL|FATAL) " "$work/test.log"; then exit 1; fi
