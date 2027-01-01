#!/bin/bash
set -euo pipefail
base=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?output dir}; mkdir -p "$out"; out=$(realpath "$out")
source=${2:-"$base"}; source=$(realpath "$source")
qs=$(command -v "${QS_BIN:-qs}")
qs=$(realpath "$qs")
failed=0
for phase in ${ISLAND_ADVERSARY_PHASES:-wallpaper wallpaper-default workspace handoff theme-race}; do
    work=$(mktemp -d)
    mkdir -p "$work"/{home,run,config,cache,data,state,project,base,dark,light,monitor,monitor-dark}
    chmod 700 "$work/run"
    for d in base dark light monitor monitor-dark; do touch "$work/$d/$d.png"; done; touch "$work/old.png" "$work/dark/safe name.png" "$work/dark/safe  name.png"
    mkdir -p "$work/home/Pictures/nested"
    touch "$work/home/Pictures/"{current.jpg,one.jpg,two.jpg,three.png,four.png} "$work/home/Pictures/nested/private.png"
    ln -s "$work/old.png" "$work/home/Pictures/escape.png"
    ln -s "$work/dark" "$work/alias"
    python3 - "$work" "$phase" <<'PY'
import sys,json
from pathlib import Path
r=Path(sys.argv[1]); phase=sys.argv[2]
(r/"noctalia-state.json").write_text(json.dumps(dict(current=str(r/"home/Pictures/current.jpg" if phase=="wallpaper-default" else r/"old.png"),wallpaper_defaults=phase=="wallpaper-default",configured_mode="auto" if phase=="wallpaper" else "dark",resolved_mode="light" if phase=="wallpaper" else "dark",per_monitor=False,monitor_dark=False,wall_fail=False,wall_noack=False,theme_source="builtin",preset="Ayu",slow_config=phase=="theme-race")))
(r/"workspaces.json").write_text(json.dumps(dict(serial=0,member="",owner=True,nightRunning=True,current="desk-1",desktops=[[0,"desk-1","One"],[1,"desk-2","Two"],[2,"desk-3","Three"]])))
PY
    cp -a "$source/services" "$source/config" "$work/project/"
    cp "$base/tests/adversary-shell.qml" "$work/project/shell.qml"
    # Strict fake CLI PATH: only shell essentials and our fixture executable.
    mkdir "$work/bin"; cp "$base/tests/adversary-bin/"* "$work/bin/"
    for command in sh cat readlink basename dirname grep awk sleep timeout find head sort realpath stat; do
      commandpath=$(command -v "$command"); ln -s "$commandpath" "$work/bin/$command"
    done
    env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_PICTURES_DIR QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" \
    \
      XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state" \
    \
      DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-real-bus.sock" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/run/no-system-bus.sock" \
        ISLAND_HARDWARE_ADVERSARY=1 ISLAND_FIXTURE_SETTINGS_DIR="$work" ISLAND_FIXTURE_STATE="$work/workspaces.json" \
        ISLAND_ADVERSARY_PHASE="$phase" PATH="$work/bin:/usr/bin" \
    \
      timeout 29s "$qs" -p "$work/project" --no-color > "$out/$phase.log" 2>&1 || failed=1
    grep -E 'PASS |FAIL |ADVERSARY COMPLETED' "$out/$phase.log" || :
    grep -Eq "ADVERSARY COMPLETED $phase pass=[1-9][0-9]* fail=0" "$out/$phase.log" || failed=1
    cp "$work/noctalia-argv" "$out/$phase.argv" 2>/dev/null || :
    rm -rf "$work"
done
exit "$failed"
