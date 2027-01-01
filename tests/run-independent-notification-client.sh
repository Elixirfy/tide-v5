#!/bin/sh
set -eu
base=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
qs=${QS_BIN:-qs}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/project/services" "$work/home" "$work/run" "$work/cache" "$work/state"
chmod 700 "$work/run"
cp "$base/services/IndependentNotificationService.qml" "$work/project/services/"
cp "$base/tests/independent-notification-fixture/independent_notification_server.py" "$work/project/services/"
cp "$base/tests/independent-notification-fixture/client.qml" "$work/project/shell.qml"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export OWN_CLIENT_LOG="$work/commands.log"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/fixture-not-real-bus"
unset WAYLAND_DISPLAY DISPLAY
(timeout 10s "$qs" -p "$work/project" --no-color > "$work/log" 2>&1 || :)
cat "$work/log"
grep -q 'OWN_CLIENT_RESULT checks=.* failures=0' "$work/log"
if grep -q 'OWN_CLIENT_FAIL:' "$work/log"; then exit 1; fi

# One initial open request and one coalesced burst. Closing before the timer
# fires must cancel the third; closed-view pulses issue no requests.
count=$(grep -c '^history$' "$work/commands.log" || :)
[ "$count" = 2 ] || { echo "OWN_CLIENT_FAIL: expected 2 history requests, got $count"; exit 1; }
echo "OWN_CLIENT_HISTORY_REQUESTS=$count"
