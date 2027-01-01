#!/usr/bin/env bash
set -euo pipefail
base="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source="${1:-$base}"
qs="${QS_BIN:-qs}"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{home,run,config,cache,data,state,project}
chmod 700 "$work/run"
cp -a "$source"/{config,components,state,services} "$work/project/"
cp "$base/tests/input/wallpaper-reconcile.qml" "$work/project/shell.qml"
cp -a "$base/tests/input/sample-wallpapers" "$work/project/"
cp "$base/tests/input/SoftwareClippingRectangle.qml" "$work/project/components/"
find "$work/project/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS
timeout 12s "$qs" -p "$work/project" --no-color 2>&1 | tee "$work/fixture.log"
grep -Eq 'WALLPAPER_RECONCILE_RESULT checks=[1-9][0-9]* failures=0' "$work/fixture.log"
