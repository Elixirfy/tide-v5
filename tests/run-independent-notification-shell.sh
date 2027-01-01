#!/bin/sh
set -eu
base=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
qs=${QS_BIN:-qs}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/project" "$work/home" "$work/run" "$work/cache" "$work/state" "$work/bin" "$work/config" "$work/data"
chmod 700 "$work/run"
cp -a "$base/shell.qml" "$base/config" "$base/state" "$base/components" "$base/services" "$work/project"
cp "$base/tests/input/SoftwareClippingRectangle.qml" "$work/project/components/"
find "$work/project/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
cp "$base/tests/independent-notification-fixture/shell-receiver.py" "$work/project/services/independent_notification_server.py"
cp "$base/tests/noctalia-fixture.sh" "$work/bin/noctalia-kwe"
chmod +x "$work/bin/noctalia-kwe"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/fixture-not-real-bus" OWN_FIXTURE_LOG="$work/own.log" ISLAND_FIXTURE_LOG="$work/noctalia.log" PATH="$work/bin:$PATH" TIDE_INDEPENDENT_NOTIFICATIONS=1 ISLAND_SHELL_ADAPTER=1
unset WAYLAND_DISPLAY DISPLAY
python3 "$base/tests/shell-adapter.py" "$work/project/shell.qml"
python3 - "$work/project/shell-adapter-test.qml" "$base/tests/independent-notification-fixture/shell-checks.qml" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1]); s=p.read_text(); base=s.split('    property int checkCount: 0',1)[0]; assert base!=s
p.write_text(base+'    property var bridgeCalls: []\n'+pathlib.Path(sys.argv[2]).read_text()+'\n}\n')
PY
(timeout 12s "$qs" -p "$work/project/shell-adapter-test.qml" --no-color > "$work/log" 2>&1 || :)
cat "$work/log"
grep -q 'OWN_SHELL_RESULT checks=.* failures=0' "$work/log"
if grep -q 'OWN_SHELL_FAIL:' "$work/log"; then exit 1; fi
if grep -q 'msg panel-open control-center notifications\|msg notification-dnd-set' "$work/noctalia.log"; then exit 1; fi
