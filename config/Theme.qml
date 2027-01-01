pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: theme
    property var kdeRoles: null
    property var qtRoles: null
    property string preferredPalette: "kde"
    property bool kdeDirty: false
    property bool qtDirty: false
    property int kdeRetries: 0
    property int qtRetries: 0
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"
    readonly property bool matchingPalettes: !!kdeRoles && !!qtRoles
        && Qt.colorEqual(kdeRoles.base, qtRoles.base)
        && Qt.colorEqual(kdeRoles.window, qtRoles.window)
        && Qt.colorEqual(kdeRoles.text, qtRoles.text)
        && Qt.colorEqual(kdeRoles.accent, qtRoles.accent)
    readonly property var systemRoles: ({
        base: systemPalette.base, window: systemPalette.window, button: systemPalette.button,
        text: systemPalette.text, muted: systemPalette.windowText,
        accent: systemPalette.highlight, ink: systemPalette.highlightedText,
        stroke: systemPalette.mid, negative: systemPalette.highlight, tertiary: null
    })
    readonly property string paletteSource: matchingPalettes ? "kde"
        : kdeRoles && qtRoles ? preferredPalette : kdeRoles ? "kde" : qtRoles ? "qt6ct" : "system"
    readonly property var roles: paletteSource === "kde" ? kdeRoles
        : paletteSource === "qt6ct" ? qtRoles : systemRoles
    readonly property color paletteAccent: roles.accent
    readonly property color surface: Qt.alpha(roles.base, 252/255)
    readonly property color text: roles.text
    readonly property color muted: contrast(roles.muted, roles.base) >= 3 ? roles.muted : roles.text
    readonly property color accent: Config.followNoctaliaAccent
        ? (contrast(paletteAccent, roles.base) >= 3 ? paletteAccent : roles.text) : Config.accent
    readonly property color subtleCard: Qt.colorEqual(roles.window, roles.base)
        ? mix(roles.base, text, 0.06) : roles.window
    readonly property color card: Qt.colorEqual(roles.button, roles.base)
        ? mix(subtleCard, text, 0.08) : roles.button
    readonly property color hoverCard: mix(card, accent, 0.10)
    readonly property color pressedCard: mix(card, accent, 0.24)
    readonly property color selectedCard: mix(card, accent, 0.16)
    readonly property color track: mix(subtleCard, muted, 0.18)
    readonly property color accentInk: contrast(roles.ink, accent) >= 4.5 ? roles.ink
        : contrast(roles.base, accent) >= contrast(text, accent) ? roles.base : text
    readonly property color stroke: matchingPalettes ? qtRoles.stroke
        : roles.stroke || mix(roles.base, muted, 0.24)
    readonly property color negative: roles.negative && contrast(roles.negative, roles.base) >= 3
        ? roles.negative : accent
    readonly property bool darkMode: luminance(roles.base) < 0.45
    readonly property color mediaOverlay: Qt.alpha(roles.base, 0.88)
    readonly property color mediaFade: Qt.alpha(roles.base, 0.53)
    readonly property color mediaText: text
    readonly property color mediaMuted: muted
    readonly property color mediaTrack: track
    // KDE exports tertiary as ForegroundNeutral; preview supplies secondary.
    readonly property var currentSwatches: [paletteAccent, roles.tertiary, roles.negative, roles.base]
        .filter(color => color !== null && color !== undefined)

    SystemPalette { id: systemPalette; colorGroup: SystemPalette.Active }

    function mix(from: color, to: color, amount: real): color {
        return Qt.rgba(from.r + (to.r - from.r) * amount,
            from.g + (to.g - from.g) * amount, from.b + (to.b - from.b) * amount, 1);
    }

    function luminance(color: color): real {
        const linear = component => component <= 0.04045
            ? component / 12.92 : Math.pow((component + 0.055) / 1.055, 2.4);
        return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b);
    }

    function contrast(a: color, b: color): real {
        const la = luminance(a), lb = luminance(b);
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
    }

    function hexColor(value: var): var {
        const raw = String(value || "").trim();
        if (!/^#(?:[0-9a-f]{6}|[0-9a-f]{8})$/i.test(raw)) return null;
        const hex = raw.slice(-6);
        const rgb = [0, 2, 4].map(i => parseInt(hex.slice(i, i + 2), 16) / 255);
        return Qt.rgba(rgb[0], rgb[1], rgb[2], 1);
    }

    function kdeColor(value: var): var {
        const raw = String(value || "").trim();
        if (/^#/.test(raw)) return hexColor(raw);
        const parts = raw.split(",").map(i => i.trim());
        if (parts.length !== 3 || parts.some(i => !/^\d{1,3}$/.test(i) || Number(i) > 255)) return null;
        return Qt.rgba(Number(parts[0]) / 255, Number(parts[1]) / 255, Number(parts[2]) / 255, 1);
    }

    function parseQt(text: string): var {
        // Qt6 QPalette role order: see island-interaction skill.
        const match = /^active_colors\s*=([^\r\n]+)$/m.exec(text);
        if (!match) return null;
        const c = match[1].split(",").map(hexColor);
        if (c.length < 21 || !c[9] || !c[10] || !c[1] || !c[6] || !c[20] || !c[12] || !c[13] || !c[3]) return null;
        const accent = c[21] || c[12];
        return { base: c[17] || c[9], window: c[10], button: c[1], text: c[7] || c[6],
            muted: c[20], accent: accent, ink: c[13], stroke: c[3], negative: null, tertiary: null };
    }

    function parseKde(text: string): var {
        // Read active KColorScheme roles; ignore inactive Header.
        const groups = {};
        let section = "";
        for (const raw of text.split(/\r?\n/)) {
            const line = raw.trim();
            if (line.startsWith("[")) {
                const group = /^\[([^\]]+)\]$/.exec(line);
                section = group ? group[1] : "";
                if (section) groups[section] = {};
                continue;
            }
            const key = /^([A-Za-z]+)=(.+)$/.exec(line);
            if (section && key) groups[section][key[1]] = kdeColor(key[2]);
        }
        const view = groups["Colors:View"] || {}, window = groups["Colors:Window"] || {};
        const button = groups["Colors:Button"] || {}, selection = groups["Colors:Selection"] || {};
        if (!view.BackgroundNormal || !window.BackgroundNormal || !button.BackgroundNormal
            || !view.ForegroundNormal || !view.ForegroundInactive
            || !selection.BackgroundNormal || !selection.ForegroundNormal) return null;
        return { base: view.BackgroundNormal, window: window.BackgroundNormal, button: button.BackgroundNormal,
            text: view.ForegroundNormal, muted: view.ForegroundInactive,
            accent: selection.BackgroundNormal, ink: selection.ForegroundNormal,
            stroke: null, negative: view.ForegroundNegative || selection.BackgroundNormal,
            tertiary: view.ForegroundNeutral || null };
    }

    function loadKde(text: string): void {
        const parsed = parseKde(text);
        if (!parsed) { failKde(); return; }
        kdeRoles = parsed;
        if (kdeDirty) preferredPalette = "kde";
        kdeDirty = false;
        kdeRetries = 0;
    }

    function loadQt(text: string): void {
        const parsed = parseQt(text);
        if (!parsed) { failQt(); return; }
        qtRoles = parsed;
        if (qtDirty) preferredPalette = "qt6ct";
        qtDirty = false;
        qtRetries = 0;
    }

    function failKde(): void {
        // Hold the last complete palette through atomic file replacement.
        if (kdeDirty && kdeRetries < 3) { kdeRetries++; reloadKde.restart(); }
        else { kdeRoles = null; kdeDirty = false; kdeRetries = 0; }
    }

    function failQt(): void {
        if (qtDirty && qtRetries < 3) { qtRetries++; reloadQt.restart(); }
        else { qtRoles = null; qtDirty = false; qtRetries = 0; }
    }

    readonly property int edgeGap: Config.notchMode ? 0 : 7
    readonly property int padding: 16
    readonly property int navigationHeight: 34
    readonly property int navigationInset: 52
    readonly property var dateLocale: I18n.locale
    readonly property int motion: 300
    readonly property int fast: 160
    readonly property int smallSize: 12
    readonly property int labelSize: 13
    readonly property int bodySize: 14
    readonly property int privacyDotSize: 8
    readonly property int privacyDotInterval: 5
    readonly property int privacyRowHeight: 24
    readonly property int privacyRowSpacing: 4
    readonly property int idleClockSize: 15
    readonly property int idleClockWeight: Font.DemiBold
    readonly property real idleClockLetterSpacing: 0.35
    Text { id: systemFontProbe; visible: false }
    readonly property string displayFont: systemFontProbe.font.family || font(["SF Pro Display", "Inter", "Red Hat Display"])
    readonly property string bodyFont: systemFontProbe.font.family || font(["SF Pro Display", "Inter", "Noto Sans"])
    // Icons are in-repo vector strokes, independent of installed icon fonts.

    function privacyColor(kind: string): color {
        const pair = kind === "mic" ? ["#42c88c", "#087c46"]
            : kind === "camera" ? ["#f67882", "#ae253b"]
            : ["#f0b44e", "#945b00"];
        return contrast(pair[0], roles.base) >= contrast(pair[1], roles.base) ? pair[0] : pair[1];
    }

    function privacyDetailHeight(count: int): int {
        return count > 0 ? Math.min(3, count) * (privacyRowHeight + privacyRowSpacing) + 4 : 0;
    }

    function font(preferred): string {
        const installed = Qt.fontFamilies();
        return preferred.find(name => installed.includes(name)) || "Sans Serif";
    }

    function widthFor(mode: string): int {
        switch (mode) {
        case "peek": return 140;
        case "expanded": return 612;
        case "controlCenter": return 446;
        case "calendar": return 408;
        case "timer": return 404;
        case "launcher": return 520;
        case "workspacePicker": return 480;
        case "power": return 532;
        case "theme": return 600;
        case "wallpaper": return 920;
        case "osd": return 264;
        case "notification": return 560;
        default: return 88;
        }
    }

    function heightFor(mode: string, hasMedia: bool, hasBacklight: bool): int {
        switch (mode) {
        case "peek": return 37;
        case "expanded": return 134;
        case "controlCenter": return 534 + (hasMedia ? 132 : 0) - (hasBacklight ? 0 : 56);
        case "calendar": return 313 + navigationInset;
        case "timer": return 208 + navigationInset;
        case "launcher": return 424;
        case "workspacePicker": return 390;
        case "power": return 149;
        case "theme": return 360;
        case "wallpaper": return 246;
        case "osd": return 39;
        case "notification": return 78;
        default: return 33;
        }
    }

    function radiusFor(mode: string): real {
        if (mode === "expanded" || mode === "notification") return 24;
        if (mode === "controlCenter" || mode === "calendar" || mode === "timer" || mode === "launcher" || mode === "workspacePicker" || mode === "power" || mode === "theme" || mode === "wallpaper") return 24;
        return heightFor(mode, false, false) / 2;
    }

    readonly property int maxHeight: Math.max(heightFor("controlCenter", true, true), heightFor("calendar", false, false)) + edgeGap

    // Legacy signature; reserve stays fixed across all modes.
    function zoneFor(mode: string, panelOpen: bool, hasMedia: bool, hasBacklight: bool): int {
        return Config.reserveSpace ? edgeGap + heightFor("collapsed", false, false)
            + Math.max(0, Config.windowGap) : 0;
    }

    // Use a coherent generated palette; prefer KDE roles when both agree.
    FileView {
        id: kdePalette
        path: theme.dataHome + "/color-schemes/noctalia.colors"
        watchChanges: true
        printErrors: false
        onFileChanged: { theme.kdeDirty = true; theme.kdeRetries = 0; reloadKde.restart(); }
        onLoaded: theme.loadKde(text())
        onLoadFailed: theme.failKde()
    }
    FileView {
        id: qtPalette
        path: theme.configHome + "/qt6ct/colors/noctalia.conf"
        watchChanges: true
        printErrors: false
        onFileChanged: { theme.qtDirty = true; theme.qtRetries = 0; reloadQt.restart(); }
        onLoaded: theme.loadQt(text())
        onLoadFailed: theme.failQt()
    }
    Timer { id: reloadKde; interval: 120; onTriggered: kdePalette.reload() }
    Timer { id: reloadQt; interval: 120; onTriggered: qtPalette.reload() }
}
