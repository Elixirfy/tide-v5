#!/usr/bin/env bash
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
src="${1:-$here/../..}"
out="${2:?output directory}"
qs="${QS_BIN:-qs}"
mkdir -p "$out"
out="$(realpath "$out")"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{project/services,run,home,config,cache,data,state}
chmod 700 "$work/run"
cp -a "$src/config" "$src/state" "$work/project/"
cp "$src/services/NotificationService.qml" "$work/project/services/"
cp "$here/notification_probe.py" "$work/project/services/"
cp "$here/preference.qml" "$work/project/shell.qml"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
export XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export TIDE_TOGGLE_LOG="$out/startup-worker.log"
: > "$TIDE_TOGGLE_LOG"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-real-bus.sock"
unset DISPLAY WAYLAND_DISPLAY
run_case() {
  export TIDE_PREF_SCENARIO="$1"
  local log="${2:-$1}"
  timeout 12s "$qs" -p "$work/project" --no-color 2>&1 | tee "$out/$log.log"
  grep -q "PREFERENCE_QA_RESULT $1 PASS" "$out/$log.log"
}
run_gate() {
  cp "$here/startup-gate.qml" "$work/project/shell.qml"
  run_case startup-disabled "$1"
  cp "$here/preference.qml" "$work/project/shell.qml"
  [[ ! -s "$TIDE_TOGGLE_LOG" ]]
}
run_case default-write-off
statefile="$(sed -n 's/.*PREFERENCE_QA_PATH //p' "$out/default-write-off.log" | tail -1)"
case "$statefile" in "$work/state/"*) ;; *) echo "Unsafe test state destination: $statefile"; exit 1;; esac
[[ "$(cat "$statefile")" == false && "$(wc -c < "$statefile")" == 6 ]]
run_case restart-off
run_gate gate-off
run_case write-on
[[ "$(cat "$statefile")" == true && "$(wc -c < "$statefile")" == 5 ]]
run_case restart-on
run_case rapid-final-off
[[ "$(cat "$statefile")" == false ]]
run_case restart-off after-rapid-restart
printf '%s\n' '"true"' > "$statefile"
run_case malformed malformed-json
[[ "$(cat "$statefile")" == '"true"' ]]
run_gate gate-malformed
printf 'true' > "$statefile"
run_case malformed malformed-no-newline
head -c 65536 /dev/zero > "$statefile"
run_case malformed oversized
[[ "$(wc -c < "$statefile")" == 65536 ]]
printf 'true\n' > "$statefile"
sed -i 's/property bool enableNotificationIsland: true/property bool enableNotificationIsland: false/' "$work/project/config/Config.qml"
run_case config-off
run_gate gate-config-off
sed -i 's/property bool enableNotificationIsland: false/property bool enableNotificationIsland: true/' "$work/project/config/Config.qml"
target="$work/untouched-fixture"
printf 'true\n' > "$target"
rm -- "$statefile"; ln -s "$target" "$statefile"
run_case malformed symlink-read
[[ "$(cat "$target")" == true && -L "$statefile" ]]
printf 'false\n' > "$target"
run_case symlink symlink-write
[[ "$(cat "$target")" == false && -L "$statefile" ]]
rm -- "$statefile"; ln "$target" "$statefile"
run_case malformed hardlink-read
run_case symlink hardlink-write
[[ "$(cat "$target")" == false && "$(stat -c %h "$target")" == 2 ]]
rm -- "$statefile"; mkfifo -m 600 "$statefile"
run_case malformed fifo-read
run_case symlink fifo-write
[[ -p "$statefile" ]]
rm -- "$statefile"; mkdir "$statefile"
run_case malformed directory-read
run_case symlink directory-write
[[ -d "$statefile" ]]
rmdir "$statefile"
# A whole-shell-state directory symlink must not redirect read or write.
statedir="$(dirname "$statefile")"
mv -- "$statedir" "$statedir.original"
mkdir "$work/foreign-state"
printf 'true\n' > "$work/foreign-state/notification-preview"
ln -s "$work/foreign-state" "$statedir"
run_case malformed parent-symlink-read
printf 'false\n' > "$work/foreign-state/notification-preview"
run_case symlink parent-symlink-write
[[ "$(cat "$work/foreign-state/notification-preview")" == false && -L "$statedir" ]]
echo 'Durability/security PASS: private bool, fresh-process persistence, rapid writes, no worker when saved off/malformed/Config-off, invalid files/dirs and linked target fail closed.'
