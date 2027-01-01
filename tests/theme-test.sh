#!/bin/sh
set -eu
base=$(CDPATH="" cd -- "$(dirname -- "$0")/.." && pwd)
qs=${1:-qs}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
for d in home run config cache data state project; do mkdir -p "$work/$d"; done
chmod 700 "$work/run"
cp -r "$base/config" "$work/project/"
cp "$base/tests/palette-shell.qml" "$work/project/shell.qml"
mkdir -p "$work/config/qt6ct/colors" "$work/data/color-schemes"
cp "$base/tests/palette-fixtures/default-dark.conf" "$work/config/qt6ct/colors/noctalia.conf"
cp "$base/tests/palette-fixtures/default-dark.colors" "$work/data/color-schemes/noctalia.colors"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
export PALETTE_FIXTURE_DIR="$base/tests/palette-fixtures"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-bus"
timeout 30s "$qs" -p "$work/project" --no-color > "$work/log" 2>&1 || :
cat "$work/log"
grep -q 'TEST PALETTE COMPLETE' "$work/log"
if grep -q 'TEST FAIL:' "$work/log"; then exit 1; fi
