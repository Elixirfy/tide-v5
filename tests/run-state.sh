#!/usr/bin/env bash
set -euo pipefail
base="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
qs="${QS_BIN:-qs}"
mkdir -p "$base"/{run,.test-home,.test-cache,.test-config,.test-data,.test-state}
chmod 700 "$base/run"
export HOME="$base/.test-home" XDG_RUNTIME_DIR="$base/run"
export XDG_CACHE_HOME="$base/.test-cache" XDG_CONFIG_HOME="$base/.test-config"
export XDG_DATA_HOME="$base/.test-data" XDG_STATE_HOME="$base/.test-state"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 20s "$qs" -p "$base/state_test.qml" --no-color 2>&1 | tee "$base/tests/state-test.log"
grep -E 'STATE_TEST_RESULT checks=[0-9]+ failures=0' "$base/tests/state-test.log"
if grep -q 'STATE_FAIL:' "$base/tests/state-test.log"; then exit 1; fi
