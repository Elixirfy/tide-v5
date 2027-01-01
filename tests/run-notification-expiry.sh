#!/usr/bin/env bash
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
base="$(cd -- "$here/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{project/services,run,home,config,cache,data,state}
chmod 700 "$work/run"
cp "$base/services/NotificationService.qml" "$work/project/services/"
cp -a "$base/config" "$base/state" "$work/project/"
cp "$here/notification-expiry-fixture/notification_probe.py" "$work/project/services/"
cp "$here/notification-expiry-qml.qml" "$work/project/shell.qml"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
export XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/fixture-no-real-bus.sock"
unset DISPLAY WAYLAND_DISPLAY
timeout 24s "${QS_BIN:-qs}" -p "$work/project" --no-color 2>&1 | tee "$work/result.log"
grep -q 'EXPIRY_RESULT PASS' "$work/result.log"
