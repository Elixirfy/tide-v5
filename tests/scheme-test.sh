#!/bin/sh
set -eu
base=$(CDPATH="" cd -- "$(dirname -- "$0")/.." && pwd)
qs=${1:-qs}
for phase in transitions external failure; do (
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT HUP INT TERM
    for d in home run config cache data state project; do mkdir -p "$work/$d"; done
    chmod 700 "$work/run"
    mkdir "$work/project/services"
    cp "$base/services/PaletteChooserService.qml" "$base/services/BuiltinPaletteSwatches.js" "$work/project/services/"
    cp "$base/tests/scheme-shell.qml" "$work/project/shell.qml"
    touch "$work/wallpaper.png"
    case "$phase" in
      transitions) initial='wallpaper m3-monochrome'; generator=m3-monochrome; expected=2;;
      external) initial='wallpaper vibrant'; generator=vibrant; expected=2;;
      failure) initial='builtin Ayu'; generator=vibrant; expected=1;;
    esac
    printf '%s\n' "$initial" > "$work/global"
    printf '%s\n' "$generator" > "$work/generator"
    export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
    export ISLAND_SCHEME_TEST=1 ISLAND_SCHEME_DIR="$work" ISLAND_SCHEME_PHASE="$phase" PATH="$base/tests/scheme-bin:$PATH"
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-bus"
    test "$(command -v noctalia-kwe)" = "$base/tests/scheme-bin/noctalia-kwe"
    echo "TEST PHASE: $phase"
    timeout 30s "$qs" -p "$work/project" --no-color > "$work/log" 2>&1 || :
    cat "$work/log" "$work/argv"
    grep -q 'TEST SCHEME COMPLETE' "$work/log"
    if grep -q 'TEST FAIL:' "$work/log"; then exit 1; fi
    test "$(grep -c 'color-scheme-set' "$work/argv")" = "$expected"
    grep -q "$(printf 'msg\tcolor-scheme-set\twallpaper\tvibrant')" "$work/argv"
    case "$phase" in
      transitions) grep -q "$(printf 'msg\tcolor-scheme-set\tbuiltin\tCatppuccin')" "$work/argv";;
      external) grep -q "$(printf 'msg\tcolor-scheme-set\tbuiltin\tAyu')" "$work/argv";;
    esac
    test "$(cat "$work/generator")" = vibrant
); done
