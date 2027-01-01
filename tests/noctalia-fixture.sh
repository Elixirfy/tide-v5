#!/usr/bin/env bash
# Explicit test-only substitute for an absent service executable.
set -euo pipefail
[[ ${ISLAND_SHELL_ADAPTER:-} == 1 && -n ${ISLAND_FIXTURE_LOG:-} ]] || exit 2
printf '%s\n' "$*" >> "$ISLAND_FIXTURE_LOG"
case "${1:-} ${2:-}" in
  'msg notification-dnd-status') if [[ -n ${ISLAND_PRIVACY_STATE:-} ]]; then printf 'on\n'; else printf 'off\n'; fi ;;
  'msg status')
    [[ -n ${ISLAND_PRIVACY_STATE:-} ]] || exit 1
    python3 - "$ISLAND_PRIVACY_STATE" <<'PYTEST'
import json,sys,time
with open(sys.argv[1],encoding="utf-8") as f: state=json.load(f)
time.sleep(state.get("delay",0))
print("malformed" if state.get("malformed",False) else json.dumps({"locked":state["locked"],"barVisible":False,"panelOpen":False}))
PYTEST
    ;;
  'msg theme-mode-get') printf 'dark\n' ;;
  'msg config-get') [[ ${3:-} != theme.mode ]] || printf 'dark\n' ;;
  'msg wallpaper-get') ;;
  'msg panel-toggle'|'msg panel-open'|'msg settings-open') printf 'ok\n' ;;
  *) exit 1 ;;
esac
