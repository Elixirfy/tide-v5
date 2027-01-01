#!/usr/bin/env bash
set -euo pipefail
base="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source="${1:-$base}"
qs="$(realpath "$(command -v "${QS_BIN:-qs}")")"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{home,run,config,cache,data,state,project,order,extra,bin}
chmod 700 "$work/run"
cp -a "$source"/{config,components,state,services} "$work/project/"
cp "$base/tests/input/wallpaper-order.qml" "$work/project/shell.qml"
cp "$base/tests/input/SoftwareClippingRectangle.qml" "$work/project/components/"
find "$work/project/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
cp "$base/tests/adversary-bin/noctalia-kwe" "$base/tests/adversary-bin/update-fixture" "$work/bin/"
python3 - "$work" <<'PY'
import json,struct,sys,zlib
from pathlib import Path
r=Path(sys.argv[1])
def chunk(typ,data):
    return struct.pack(">I",len(data))+typ+data+struct.pack(">I",zlib.crc32(typ+data)&0xffffffff)
def png(n):
    rgb=bytes([n%256,(n*3)%256,(n*5)%256])
    return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",8,8,8,2,0,0,0))+chunk(b"IDAT",zlib.compress((b"\0"+rgb*8)*8))+chunk(b"IEND",b"")
for n,name in enumerate(("z.png","qmr7or.png","a.png","m.png","b.png"),1):
    (r/"order"/name).write_bytes(png(n*39))
for n in range(60):
    (r/"extra"/f"extra-{n:02}.png").write_bytes(png(n*17))
(r/"extra"/"zz-extra.png").write_bytes(png(200))
(r/"noctalia-state.json").write_text(json.dumps(dict(current=str(r/"order/qmr7or.png"),
    wallpaper_directory=str(r/"order"),wallpaper_defaults=True,configured_mode="dark",resolved_mode="dark",
    per_monitor=False,monitor_dark=False,wall_fail=False,wall_noack=False,theme_source="builtin",preset="Nord")))
PY
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-real-bus.sock" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/run/no-system-bus.sock"
export ISLAND_HARDWARE_ADVERSARY=1 ISLAND_FIXTURE_SETTINGS_DIR="$work" PATH="$work/bin:/usr/bin"
unset DISPLAY WAYLAND_DISPLAY XDG_PICTURES_DIR
timeout 32s "$qs" -p "$work/project" --no-color --log-rules "qml.debug=true" 2>&1 | tee "$work/run.log"
grep -Eq 'WALLPAPER_ORDER_RESULT checks=[1-9][0-9]* failures=0' "$work/run.log"
python3 - "$work" <<'PY'
import json,sys
from pathlib import Path
root=Path(sys.argv[1])
rows=[json.loads(line) for line in (root/"noctalia-argv").read_text().splitlines()]
writes=[Path(row[-1]).name for row in rows if row[1]=="wallpaper-set"]
assert writes == ["a.png","z.png","m.png","qmr7or.png","a.png"], writes
assert not any(row[1] in ("theme-mode-set","theme-mode-toggle","color-scheme-set") for row in rows)
state=json.loads((root/"noctalia-state.json").read_text())
assert state["theme_source"]=="wallpaper" and state["resolved_mode"]=="light"
print("PASS exact five intended fixture writes, no theme write")
PY
