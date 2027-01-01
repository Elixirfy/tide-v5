#!/usr/bin/env bash
# Explicit test-only substitute for an absent service executable.
set -euo pipefail
[[ ${ISLAND_SHELL_ADAPTER:-} == 1 && -n ${ISLAND_FIXTURE_LOG:-} ]] || exit 2
printf '%s\n' "$*" >> "$ISLAND_FIXTURE_LOG"
case "${1:-} ${2:-}" in
  'msg notification-dnd-status') printf 'off\n' ;;
  'msg theme-mode-get') printf 'dark\n' ;;
  'msg config-get') [[ ${3:-} != theme.mode ]] || printf 'dark\n' ;;
  'msg wallpaper-get') ;;
  'msg panel-toggle'|'msg panel-open'|'msg settings-open') printf 'ok\n' ;;
  *) exit 1 ;;
esac
