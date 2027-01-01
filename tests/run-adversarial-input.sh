#!/usr/bin/env bash
# Actual QtTest input against isolated offscreen QML/system fixtures.
# No real compositor, screen capture, notifications or session actions.
set -euo pipefail
base="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$(mktemp -d)}"
mkdir -p "$out"
out="$(realpath "$out")"
printf 'Adversarial input logs: %s\n' "$out"
fail=0
for spec in workspace-default:en_US.UTF-8:1280:720 workspace-idle:en_US.UTF-8:1280:720 topology-identity:en_US.UTF-8:1280:720 rapid-click:en_US.UTF-8:1280:720 hover:en_US.UTF-8:1280:720 keyboard:en_US.UTF-8:1280:720 notifications:en_US.UTF-8:1280:720 keyboard:vi_VN.UTF-8:420:690 notifications:vi_VN.UTF-8:420:690; do
    IFS=: read -r scenario locale width height <<< "$spec"
    if [[ -n ${ISLAND_ADVERSARIAL_FILTER:-} && "$scenario" != "$ISLAND_ADVERSARIAL_FILTER" ]]; then continue; fi
    dst="$out/$scenario-${locale%%.*}-$width"
    printf '\n=== %s ===\n' "$spec"
    if ISLAND_PREVIEW_QML=adversarial-user.qml ISLAND_BREAK_CASE="$scenario" ISLAND_PREVIEW_LOCALE="$locale" ISLAND_PREVIEW_WIDTH="$width" ISLAND_PREVIEW_HEIGHT="$height" "$base/tests/input/render-preview.sh" "$base" "$dst" > "$dst.run.log" 2>&1; then
        if ! python3 - "$dst.run.log" <<'PY'
import pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text()
m=re.search(r'USER_BREAK_TESTS\s+\S+\s+(\d+)\s*/\s*(\d+)\s+passed',s)
if not m or int(m.group(1))!=int(m.group(2)) or re.search(r'\bFAIL\b',s):
    raise SystemExit(1)
print(m.group(0))
PY
        then fail=1; tail -40 "$dst.run.log"; fi
    else fail=1; tail -40 "$dst.run.log"; fi
done
exit "$fail"
