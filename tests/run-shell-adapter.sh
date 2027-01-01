#!/usr/bin/env bash
set -euo pipefail
base="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
src="$(realpath "${1:-$base}")"
qs="${QS_BIN:-qs}"
work="$(mktemp -d "$base/tests/shell-adapter.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{config,run,home,.cache,.config,.data,.state,bin}
chmod 700 "$work/run"
cp -a "$src"/{shell.qml,config,state,components,services} "$work/config"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run"
export XDG_CACHE_HOME="$work/.cache" XDG_CONFIG_HOME="$work/.config"
export XDG_DATA_HOME="$work/.data" XDG_STATE_HOME="$work/.state"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS
# Keep the production QML bridge intact. Only the absent external Noctalia
# program is a test-only fixture; every accepted command is logged.
cp "$base/tests/noctalia-fixture.sh" "$work/bin/noctalia-kwe"
chmod +x "$work/bin/noctalia-kwe"
export PATH="$work/bin:$PATH" ISLAND_SHELL_ADAPTER=1
export ISLAND_FIXTURE_LOG="$work/noctalia-calls.log"
if [ "${ISLAND_TEST_PRIVACY_ONLY:-0}" = 1 ]; then
    cp "$base/tests/privacy-fixture/busctl" "$work/bin/busctl"
    export ISLAND_PRIVACY_STATE="$work/privacy-state.json"
    printf '%s\n' '{"seq":0,"owner":true,"locked":false,"event":"ActiveChanged"}' > "$ISLAND_PRIVACY_STATE"
fi
# Full entry point smoke: the cloud offscreen platform has no PanelWindow backend.
set +e
timeout 5s "$qs" -p "$work/config" --no-color > "$base/tests/shell-merged-entry.log" 2>&1
entry_status=$?
set -e
printf 'DIRECT_ENTRY_EXIT=%s\n' "$entry_status"
cat "$base/tests/shell-merged-entry.log"
# Test actual root logic/visual components with a native Qt offscreen adapter.
# Optional preview-only clip substitution for hosts without shader support.
if [ "${ISLAND_TEST_SOFTWARE_CLIP:-0}" = 1 ]; then
    echo "TEST-ONLY SOFTWARE CLIP: native rounded shader clipping not verified"
    cp "$base/tests/input/SoftwareClippingRectangle.qml" "$work/config/components/"
    find "$work/config/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml \
        -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
fi
python3 "$base/tests/shell-adapter.py" "$work/config/shell.qml"
timeout 20s "$qs" -p "$work/config/shell-adapter-test.qml" --no-color 2>&1 | tee "$base/tests/shell-adapter-test.log"
grep -E 'SHELL_TEST_RESULT checks=[0-9]+ failures=0' "$base/tests/shell-adapter-test.log"
if grep -q 'SHELL_FAIL:' "$base/tests/shell-adapter-test.log"; then exit 1; fi
cp "$work/noctalia-calls.log" "$base/tests/shell-adapter-noctalia.log"
if [ "${ISLAND_TEST_NOTIFICATION_ONLY:-0}" != 1 ] && [ "${ISLAND_TEST_PRIVACY_ONLY:-0}" != 1 ]; then
    grep -F 'msg panel-toggle noctalia/wallhaven:browser' "$base/tests/shell-adapter-noctalia.log"
    grep -F 'msg panel-toggle launcher /calc' "$base/tests/shell-adapter-noctalia.log"
    grep -F 'msg settings-open' "$base/tests/shell-adapter-noctalia.log"
fi
if [ "${ISLAND_TEST_PRIVACY_ONLY:-0}" != 1 ]; then
    grep -F 'msg panel-open control-center notifications' "$base/tests/shell-adapter-noctalia.log"
fi

# Opening native pages is read-only. Fail if any test accidentally executes
# a power, session, theme, wallpaper or capture action.
if grep -Eq '^msg (session( |$)|wallpaper-set( |$)|theme-mode-(set|toggle)( |$)|notification-dnd-set( |$)|screenshot-region( |$))' "$base/tests/shell-adapter-noctalia.log"; then
    echo 'FAIL: unexpected device/session mutation in shell rendering test' >&2
    exit 1
fi
