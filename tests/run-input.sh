#!/usr/bin/env bash
# Native QtTest interaction on an isolated scene, not real Wayland input.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "$here/.." && pwd)"
fixture="$here/input"
qs="${QS_BIN:-qs}"
input_qml="${ISLAND_INPUT_QML:-interaction.qml}"
case "$input_qml" in interaction.qml|navigation-interaction.qml) ;; *) echo "Unknown input fixture"; exit 2;; esac
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{project,run,home/.config,home/.cache,home/.local/share,home/.local/state,empty-data,output}
chmod 700 "$work/run"
cp -a "$root"/{components,config,state,services} "$work/project/"
cp "$fixture/$input_qml" "$work/project/interaction.qml"
cp "$fixture/LocaleTestLabels.js" "$work/project/LocaleTestLabels.js"
cp "$fixture/sample-art.svg" "$work/project/"
cp -a "$fixture/sample-wallpapers" "$work/project/"
# Qt's offscreen software renderer cannot display the ShaderEffect-backed
# rounded clip. This fallback is applied to the test copy only.
cp "$fixture/SoftwareClippingRectangle.qml" "$work/project/components/"
find "$work/project/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml \
  -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run"
export XDG_CONFIG_HOME="$work/home/.config" XDG_CACHE_HOME="$work/home/.cache"
export XDG_DATA_HOME="$work/home/.local/share" XDG_STATE_HOME="$work/home/.local/state"
export XDG_DATA_DIRS="$work/empty-data"
# Use only bundled synthetic role fixtures, never the user session.
mkdir -p "$XDG_CONFIG_HOME/qt6ct/colors" "$XDG_DATA_HOME/color-schemes"
cp "$here/palette-fixtures/default-dark.conf" "$XDG_CONFIG_HOME/qt6ct/colors/noctalia.conf"
cp "$here/palette-fixtures/default-dark.colors" "$XDG_DATA_HOME/color-schemes/noctalia.colors"
preview_locale="${ISLAND_PREVIEW_LOCALE:-en_US.UTF-8}"
case "$preview_locale" in en_US.UTF-8|vi_VN.UTF-8) ;; *) echo "Use en_US.UTF-8 or vi_VN.UTF-8 for the localized fixture"; exit 2;; esac
export LC_ALL="$preview_locale" LANG="$preview_locale" LANGUAGE="${preview_locale%.*}"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_NO_XDG_DESKTOP_PORTAL=1
export ISLAND_PREVIEW_OUTPUT="$work/output" ISLAND_PREVIEW_LAUNCH_LOG="$work/launcher-fixture.log"
export ISLAND_PREVIEW_WIDTH="${ISLAND_PREVIEW_WIDTH:-1280}" ISLAND_PREVIEW_HEIGHT="${ISLAND_PREVIEW_HEIGHT:-720}"
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS
python3 "$fixture/setup-desktop-fixtures.py" "$work"
input_log="$here/input-test-${preview_locale}.log"
if [[ $input_qml == navigation-interaction.qml ]]; then input_log="$here/navigation-input-test-${preview_locale}.log"; fi
timeout 75s "$qs" -p "$work/project/interaction.qml" --no-color 2>&1 | tee "$input_log"
python3 - "$input_log" <<'PY'
import pathlib,re,sys
t=pathlib.Path(sys.argv[1]).read_text()
m=re.search(r'INTERACTION TESTS:\s*(\d+)\s*/\s*(\d+)\s+passed',t)
if not m or m.group(1)!=m.group(2):
    raise SystemExit('Interaction checks did not all pass')
print("Verified QtTest interaction:", m.group(1), "/", m.group(2))
PY
