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
cp "$src/services/NotificationService.qml" "$work/project/services/"
cp -a "$src/config" "$src/state" "$work/project/"
cp "$here/notification_probe.py" "$work/project/services/"
cp "$here/service-toggle.qml" "$work/project/shell.qml"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
export XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export TIDE_TOGGLE_LOG="$out/worker-lifecycle.log"
: > "$TIDE_TOGGLE_LOG"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-real-bus.sock"
unset DISPLAY WAYLAND_DISPLAY
timeout 47s "$qs" -p "$work/project" --no-color 2>&1 | tee "$out/render.log"
grep -q 'TOGGLE_QA_RESULT PASS' "$out/render.log"
python3 - "$TIDE_TOGGLE_LOG" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1])
rows=[line.split() for line in p.read_text().splitlines()]
starts=[r for r in rows if r[0]=="start"]
assert len(starts)==3,starts
assert len({r[1] for r in starts})==3,starts
# All helpers must have exited/no live PID belonging to this synthetic worker.
for _,g,pid in starts:
    proc=pathlib.Path(f"/proc/{pid}/cmdline")
    try: args=proc.read_bytes()
    except OSError: continue
    assert b"notification_probe.py" not in args or g.encode() not in args, (g,pid)
print("Lifecycle PASS: three fresh generations, no synthetic worker remains")
PY
