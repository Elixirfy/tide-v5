#!/bin/sh
set -eu
here=$(CDPATH="" cd -- "$(dirname -- "$0")" && pwd)
qs=${1:-qs}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
# POSIX shell need not support brace expansion.
for subdir in home run config cache data state project; do mkdir -p "$work/$subdir"; done
chmod 700 "$work/run"
cat > "$work/workspaces.json" <<'JSON'
{"serial":0,"member":"","owner":true,"nightRunning":true,"current":"desk-1","desktops":[[0,"desk-1","Desktop 1"],[1,"desk-2","Desktop 2"],[2,"desk-3","Desktop 3"]]}
JSON
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config"
export XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
# Do not read a logged-in compositor or media player's session bus.
export DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/fixture-no-real-bus.sock"
export ISLAND_TEST_SESSION_BUS=1 ISLAND_FIXTURE_STATE="$work/workspaces.json"
if ! find /sys/class/backlight -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null | grep -q .; then
    export ISLAND_TEST_NO_BACKLIGHT=1
fi
export ISLAND_FIXTURE_LOG="$work/noctalia-commands" ISLAND_FIXTURE_SETTINGS_DIR="$work" PATH="$here/bin:$PATH"
mkdir -p "$work/wallpapers/sub" "$work/outside"
for name in "01 first#file.png" "02 second.jpg" "03 third.webp" "04 fourth.png" "05 fifth.jpg" "06 sixth.png"; do
    touch "$work/wallpapers/$name"
done
touch "$work/wallpapers/sub/private.png" "$work/outside/other.jpg" "$work/wallpapers/not-a-picture.txt"
ln -s "$work/outside/other.jpg" "$work/wallpapers/escape.jpg"
printf '%s\n' "$work/wallpapers" > "$work/wallpaper-dir"
printf '%s\n' "$work/wallpapers/02 second.jpg" > "$work/wallpaper-current"
test "$(command -v noctalia-kwe)" = "$here/bin/noctalia-kwe"
cp -a "$here/../services" "$work/project/"
cp -a "$here/../config" "$work/project/"
mkdir -p "$work/project/components"
cp "$here/../components/Calculator.js" "$work/project/components/"
if [ "${ISLAND_TEST_APPEARANCE_ONLY:-}" = 1 ]; then
    cp "$here/appearance-shell.qml" "$work/project/shell.qml"
else
    cp "$here/backend-shell.qml" "$work/project/shell.qml"
fi
timeout 25s "$qs" -p "$work/project" --no-color > "$work/test.log" 2>&1 || :
cat "$work/test.log"
if [ "${ISLAND_TEST_APPEARANCE_ONLY:-}" = 1 ]; then
    cat "$ISLAND_FIXTURE_LOG"
    grep -q 'TEST APPEARANCE COMPLETE' "$work/test.log"
    if grep -q 'TEST FAIL:' "$work/test.log"; then exit 1; fi
    grep -q "$(printf 'msg\ttheme-mode-set\tauto\t')" "$ISLAND_FIXTURE_LOG"
    grep -q "$(printf 'msg\twallpaper-set\tTEST-1\t')" "$ISLAND_FIXTURE_LOG"
    grep -q "$(printf 'msg\tsession\tlock-and-suspend\t')" "$ISLAND_FIXTURE_LOG"
    test "$(grep -c "$(printf 'msg\tsession\t')" "$ISLAND_FIXTURE_LOG")" = 1
    exit
fi
grep -q 'TEST BACKEND COMPLETE' "$work/test.log"
if grep -q 'TEST FAIL:' "$work/test.log"; then exit 1; fi
echo 'NOCTALIA ARGV fixture log:'
cat "$ISLAND_FIXTURE_LOG"
test "$(grep -c 'noctalia/wallhaven:browser' "$ISLAND_FIXTURE_LOG")" = 1
if grep -q clipboard "$ISLAND_FIXTURE_LOG"; then exit 1; fi
grep -q "$(printf 'msg\tpanel-toggle\tcontrol-center\tnotifications\t')" "$ISLAND_FIXTURE_LOG"
grep -q "$(printf 'msg\tnotification-show\tDynamic Island\t')" "$ISLAND_FIXTURE_LOG"
grep -q "$(printf 'msg\tsettings-open\t')" "$ISLAND_FIXTURE_LOG"
grep -q "$(printf 'msg\tpanel-toggle\tlauncher\t/calc\t')" "$ISLAND_FIXTURE_LOG"
grep -q "$(printf 'msg\tpanel-open\tcontrol-center\tnetwork\t')" "$ISLAND_FIXTURE_LOG"
grep -q "$(printf 'msg\tnotification-dnd-set\ton\t')" "$ISLAND_FIXTURE_LOG"
grep -q "$(printf 'msg\ttheme-mode-toggle\t')" "$ISLAND_FIXTURE_LOG"
grep -q "spectacle.*--region" "$ISLAND_FIXTURE_LOG"
