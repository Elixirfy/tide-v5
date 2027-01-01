#!/bin/bash
set -euo pipefail
base=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?output}; mkdir -p "$out"
source=${2:-"$base"}
qs=${QS_BIN:-qs}
failed=0
for locale in ${ISLAND_ADVERSARY_LOCALES:-en_US.UTF-8 vi_VN.UTF-8}; do
  work=$(mktemp -d)
  mkdir -p "$work"/{home,run,config,cache,data,state,project}
  chmod 700 "$work/run"
  cp -a "$source"/{components,config,state,services} "$work/project/"
  cp "$base/tests/adversary-ui.qml" "$work/project/shell.qml"
  # software fallback only necessary for any clipping widgets in CC
  cp "$base/tests/input/SoftwareClippingRectangle.qml" "$work/project/components/SoftwareClippingRectangle.qml"
  find "$work/project/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
  env -u DISPLAY -u WAYLAND_DISPLAY LANG="$locale" LC_ALL="$locale" LANGUAGE="${locale%.*}" QT_SCALE_FACTOR=1.25 \
      QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" \
      XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state" \
      DBUS_SESSION_BUS_ADDRESS="unix:path=$work/run/no-bus.sock" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/run/no-system-bus.sock" \
      timeout 22s "$qs" -p "$work/project" --no-color > "$out/$locale.log" 2>&1 || failed=1
  grep -E 'PASS |FAIL |UI ADVERSARY COMPLETED' "$out/$locale.log" || :
  grep -Eq "UI ADVERSARY COMPLETED pass=[1-9][0-9]* fail=0" "$out/$locale.log" || failed=1
  rm -rf "$work"
done
exit "$failed"
