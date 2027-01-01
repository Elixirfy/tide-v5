#!/usr/bin/env bash
# Synthetic offscreen QML only; no real NotificationCenter calls.
set -euo pipefail
base="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$(mktemp -d)}"
mkdir -p "$out"
out="$(realpath "$out")"
export ISLAND_PREVIEW_QML=notification-toggle-adversary.qml
export ISLAND_TEST_TOGGLE_OBJECT=islandNotificationToggle
fail=0
for spec in 'activity:en_US.UTF-8:1280:720:Island notification previews' 'ui:en_US.UTF-8:1280:720:Island notification previews' 'ui:vi_VN.UTF-8:420:690:Hiện thông báo trên Island'; do
    IFS=: read -r scenario locale width height label <<< "$spec"
    dst="$out/${scenario}-${locale%%.*}-$width"
    activity=0
    [[ $scenario != activity ]] || activity=1
    if ISLAND_TEST_TOGGLE_ACTIVITY="$activity" ISLAND_PREVIEW_LOCALE="$locale" ISLAND_PREVIEW_WIDTH="$width" ISLAND_PREVIEW_HEIGHT="$height" ISLAND_TEST_TOGGLE_LABEL="$label" "$base/tests/input/render-preview.sh" "$base" "$dst" > "$dst.run.log" 2>&1; then
       if ! python3 - "$dst.run.log" <<'PY'
import pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text()
m=re.search(r'USER_TOGGLE_TESTS\s+(\d+)\s*/\s*(\d+)\s+passed',s)
if not m or int(m.group(1))!=int(m.group(2)) or re.search(r'\bFAIL\b',s): raise SystemExit(1)
print(m.group(0))
PY
       then fail=1; tail -25 "$dst.run.log"; fi
    else fail=1; tail -30 "$dst.run.log"; fi
done
exit "$fail"
