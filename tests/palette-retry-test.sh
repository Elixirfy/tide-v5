#!/bin/sh
set -eu
base=$(CDPATH="" cd -- "$(dirname -- "$0")/.." && pwd)
qs=${1:-qs}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
for d in home run config cache data state project; do mkdir -p "$work/$d"; done
chmod 700 "$work/run"
mkdir "$work/project/services"
cp "$base/services/PaletteChooserService.qml" "$base/services/BuiltinPaletteSwatches.js" "$work/project/services/"
cp "$base/tests/palette-retry-shell.qml" "$work/project/shell.qml"
touch "$work/first.png" "$work/Đường phố #100% 🏞️.png"
printf '%s\n' "$work/first.png" > "$work/path"
printf 'vibrant\n' > "$work/generator"
printf 'fail\n' > "$work/preview"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
export ISLAND_PALETTE_RETRY_TEST=1 ISLAND_PALETTE_RETRY_DIR="$work" PATH="$base/tests/palette-retry-bin:$PATH"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-bus"
test "$(command -v noctalia-kwe)" = "$base/tests/palette-retry-bin/noctalia-kwe"
timeout 25s "$qs" -p "$work/project" --no-color > "$work/log" 2>&1 || :
cat "$work/log"
grep -q 'TEST PALETTE RETRY COMPLETE' "$work/log"
if grep -q 'TEST FAIL:' "$work/log"; then exit 1; fi
test ! -e "$work/unexpected-writes"
test "$(wc -l < "$work/preview-argv")" = 4
