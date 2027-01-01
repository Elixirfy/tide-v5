#!/usr/bin/env bash
set -eo pipefail
R=$(cd -- "$(dirname -- "$0")" && pwd)
SRC=$(realpath "${1:?provide actual project source}")
OUT=$(realpath -m "${2:?provide output directory}")
mkdir -p "$OUT"
WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT
mkdir -p "$WORK/config" "$WORK/run" "$WORK/home/.config/qt6ct/colors" "$WORK/home/.cache" "$WORK/home/.local/share" "$WORK/home/.local/state"
chmod 700 "$WORK/run"
cp -a "$SRC"/{components,config,state,services} "$WORK/config/"
cp "$R/${ISLAND_PREVIEW_QML:-preview.qml}" "$WORK/config/preview.qml"
cp "$R/sample-art.svg" "$WORK/config/sample-art.svg"
[ ! -f "$R/solid-swatch.svg" ] || cp "$R/solid-swatch.svg" "$WORK/config/solid-swatch.svg"
[ ! -f "$R/LocaleTestLabels.js" ] || cp "$R/LocaleTestLabels.js" "$WORK/config/LocaleTestLabels.js"
cp -a "$R/sample-wallpapers" "$WORK/config/sample-wallpapers"
if [ "${ISLAND_PREVIEW_QML:-preview.qml}" = picker-cardinality-audit.qml ]; then
 python3 "$R/setup-cardinality-fixtures.py" "$WORK/config/picker-audit-fixtures"
fi
# Offscreen Qt supports the software scenegraph only on this cloud host.
# Quickshell's ClippingRectangle is a ShaderEffect, so its content otherwise disappears.
# Apply a preview-only native Rectangle/rectangular clip fallback. All actual Island
# layout, controls, icons, data bindings, animation and state are preserved.
cp "$R/SoftwareClippingRectangle.qml" "$WORK/config/components/SoftwareClippingRectangle.qml"
find "$WORK/config/components" -name '*.qml' ! -name SoftwareClippingRectangle.qml -exec sed -i 's/\bClippingRectangle[[:space:]]*{/SoftwareClippingRectangle {/g' {} +
printf '%s\n' 'Renderer: Quickshell 0.3.2, Qt software offscreen; PREVIEW-ONLY ClippingRectangle replaced by native Rectangle + rectangular content clip. Rounded shader clip/Wayland compositor not validated. System values are deterministic fixture data.' > "$OUT/renderer.txt"
DEFAULT_PALETTE="$R/../palette-fixtures/default-dark.conf"
PALETTE=${ISLAND_PREVIEW_PALETTE:-$DEFAULT_PALETTE}
if [ -f "$PALETTE" ]; then cp "$PALETTE" "$WORK/home/.config/qt6ct/colors/noctalia.conf"; sha256sum "$PALETTE" | cut -d ' ' -f 1 | sed 's/^/Fixture palette SHA256: /' >> "$OUT/renderer.txt"; fi
PREVIEW_LOCALE=${ISLAND_PREVIEW_LOCALE:-en_US.UTF-8}
export LC_ALL="$PREVIEW_LOCALE" LANG="$PREVIEW_LOCALE" LANGUAGE="${PREVIEW_LOCALE%.*}"
printf 'Fixture locale: %s\n' "$PREVIEW_LOCALE" >> "$OUT/renderer.txt"
KDE_PALETTE=${ISLAND_PREVIEW_KDE_PALETTE:-$R/../palette-fixtures/default-dark.colors}
if [ -f "$KDE_PALETTE" ]; then
 mkdir -p "$WORK/home/.local/share/color-schemes"
 cp "$KDE_PALETTE" "$WORK/home/.local/share/color-schemes/noctalia.colors"
 sha256sum "$KDE_PALETTE" | cut -d ' ' -f 1 | sed 's/^/Fixture KDE palette SHA256: /' >> "$OUT/renderer.txt"
fi
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_NO_XDG_DESKTOP_PORTAL=1
export HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/run" XDG_CONFIG_HOME="$WORK/home/.config" XDG_CACHE_HOME="$WORK/home/.cache" XDG_STATE_HOME="$WORK/home/.local/state" XDG_DATA_HOME="$WORK/home/.local/share"
python3 "$R/setup-desktop-fixtures.py" "$WORK"
mkdir -p "$WORK/empty-data"
export XDG_DATA_DIRS="$WORK/empty-data"
export ISLAND_PREVIEW_OUTPUT="$OUT" ISLAND_PREVIEW_LAUNCH_LOG="$WORK/launcher-fixture.log" TZ=Asia/Ho_Chi_Minh
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS
# Noctalia/compositor operations are stubbed by fixture objects and never launched.
set +e
timeout 75 "${QS_BIN:-qs}" -p "$WORK/config/preview.qml" --no-color 2>&1 | tee "$OUT/render.log"
status=${PIPESTATUS[0]}
set -e
if [ -f "$WORK/launcher-fixture.log" ]; then cp "$WORK/launcher-fixture.log" "$OUT/launcher-fixture.log"; fi
exit "$status"
