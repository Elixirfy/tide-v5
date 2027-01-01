import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../config"

// Browse locally; only commit() writes the real Noctalia setting.
FocusScope {
    id: themePage
    objectName: "island-theme"
    required property bool shown
    property var control: null
    signal backRequested
    signal openPanel(string panel)

    readonly property bool available: control?.themeAvailable ?? false
    readonly property string selectedMode: control?.themeConfiguredMode || control?.themeMode || ""
    readonly property var schemes: control?.themeSchemes ?? []
    readonly property string schemeId: control?.currentThemeId ?? ""
    readonly property string configuredSchemeId: control?.configuredThemeId || schemeId
    readonly property bool wallpaperOverride: !!schemeId && !!configuredSchemeId && schemeId !== configuredSchemeId
    readonly property bool schemeAvailable: control?.schemeAvailable ?? false
    readonly property bool schemeBusy: control?.schemeBusy ?? false
    readonly property bool previewBusy: control?.schemePreviewBusy ?? false

    property string focusedId: ""
    readonly property string previewId: focusedId
    readonly property int focusedIndex: schemes.findIndex(item => item.id === focusedId)
    readonly property int previewIndex: schemes.findIndex(item => item.id === previewId)
    readonly property var previewScheme: previewIndex >= 0 ? schemes[previewIndex] : null
    readonly property bool previewApplied: !!previewScheme && previewId === schemeId
    readonly property bool previewConfigured: !!previewScheme && previewId === configuredSchemeId
    readonly property bool previewSelectable: !!previewScheme && previewScheme.selectable !== false
    readonly property bool canApply: !modeFocus && schemeAvailable && !schemeBusy && previewSelectable && !previewConfigured
    property bool userNavigated: false
    property real wheelDelta: 0
    property bool modeFocus: false
    property string modePreview: "auto"
    readonly property real visualPosition: travel.position
    readonly property int visualDestination: travel.destination
    readonly property bool carouselMoving: travel.moving
    CarouselMotion { id: travel; count: themePage.schemes.length }
    readonly property bool compact: width < 445
    readonly property bool shortPanel: height < 300
    readonly property var choices: [
        {id:"dark",label:I18n.tr("Dark"),icon:"moon"},
        {id:"light",label:I18n.tr("Light"),icon:"sun"},
        {id:"auto",label:I18n.tr("Auto"),icon:"adjust"}
    ]
    readonly property var previewColors: colorsFor(previewScheme)
    readonly property color previewSurface: surfaceFor(previewScheme)
    readonly property color previewText: readableText(previewSurface)
    readonly property color previewMuted: Theme.mix(previewSurface, previewText, .72)
    readonly property color previewAccent: accentFor(previewScheme, previewColors)
    readonly property string previewStatus: statusFor(previewScheme)
    readonly property string previewWallpaper: wallpaperFor(previewScheme)

    function surfaceFor(item): color {
        return item?.id === schemeId ? Theme.surface
            : Theme.hexColor(item?.surface) || Theme.subtleCard;
    }
    function readableText(surface: color): color {
        if (Theme.contrast(Theme.text, surface) >= 4.5) return Theme.text;
        if (Theme.contrast(Theme.surface, surface) >= 4.5) return Theme.surface;
        return Theme.luminance(surface) < .48 ? "#ffffff" : "#111111";
    }
    function accentFor(item, colors): color {
        return item?.id === schemeId ? Theme.paletteAccent : colors.length ? colors[0] : Theme.accent;
    }
    function statusFor(item): string {
        if (schemeBusy) return I18n.tr("Loading...");
        const applied = !!item && item.id === schemeId;
        const configured = !!item && item.id === configuredSchemeId;
        if (!item || item.selectable === false) return applied && wallpaperOverride
            ? I18n.tr("Active wallpaper override") + " · " + I18n.tr("Read-only theme")
            : I18n.tr("Read-only theme");
        const source = item.source === "wallpaper" ? I18n.tr("Follows wallpaper") : I18n.tr("Fixed preset");
        if (applied && configured) return source + " · " + I18n.tr("Applied");
        if (applied && !configured)
            return I18n.tr("Active wallpaper override") + " · " + I18n.tr("Enter set default");
        if (configured && wallpaperOverride)
            return source + " · " + I18n.tr("Default") + " · " + I18n.tr("Active wallpaper override");
        return source + " · " + I18n.tr("Preview") + " · " + I18n.tr("Enter Apply");
    }
    function wallpaperFor(item): string {
        if (item?.source !== "wallpaper") return "";
        // Live bridge obtains this from the same authoritative palette snapshot.
        if (control?.themeWallpaperUrl !== undefined) return control.themeWallpaperUrl;
        const activePath = control?.wallpaperCurrent || "";
        return (control?.wallpapers || []).find(entry => entry.path === activePath)?.url || "";
    }

    function nameFor(item): string {
        if (!item) return "";
        if (item.source === "wallpaper" && /^(Wallpaper|Current wallpaper|Wallpaper colors)$/i.test(item.name || ""))
            return I18n.tr("Wallpaper colors");
        return item.name || item.id || "";
    }
    function colorsFor(item): var {
        if (!item) return [];
        const valid = value => /^#[0-9a-f]{6}$/i.test(String(value))
            || /^#[0-9a-f]{8}$/i.test(String(value));
        const colors = (item.colors || []).filter(valid);
        // Only the applied scheme can use the live palette as fallback.
        if (!colors.length && item.id === schemeId)
            return (Theme.currentSwatches || []).map(value => String(value)).filter(valid).slice(0, 5);
        if (valid(item.surface)) colors.push(item.surface);
        return colors.slice(0, 5);
    }

    function initializeFocus(): void {
        if (!schemes.length) { focusedId = ""; return; }
        if (!userNavigated && schemes.some(item => item.id === schemeId)) {
            focusedId = schemeId;
            return;
        }
        if (schemes.some(item => item.id === focusedId)) return;
        focusedId = schemes.find(item => item.id === schemeId)?.id || schemes[0].id;
    }
    function normalizeMode(): void {
        modePreview = choices.some(item => item.id === selectedMode) ? selectedMode : "auto";
    }
    function modeLabel(id: string): string {
        return choices.find(item => item.id === id)?.label || I18n.tr("Auto");
    }
    function refresh(): void {
        if (!shown || !control) return;
        if (typeof control.refreshStatus === "function") control.refreshStatus();
        if (typeof control.refreshSchemes === "function") control.refreshSchemes();
    }
    function begin(): void {
        focusedId = "";
        modeFocus = false;
        userNavigated = false;
        wheelDelta = 0;
        normalizeMode();
        initializeFocus();
        travel.reset(focusedIndex);
        refresh();
        Qt.callLater(() => { if (themePage.shown) themePage.forceActiveFocus(Qt.OtherFocusReason); });
    }
    onShownChanged: {
        if (shown) begin();
        else {
                modeFocus = false;
                wheelDelta = 0;
        }
    }
    onSchemesChanged: { if (shown) { initializeFocus(); travel.sync(focusedIndex); } }
    onSchemeIdChanged: { if (shown && !userNavigated) { initializeFocus(); travel.sync(focusedIndex); } }
    onSelectedModeChanged: { if (!modeFocus) normalizeMode(); }


    function focusScheme(item, offset: int): void {
        if (!item) return;
        if (modeFocus) { modeFocus = false; normalizeMode(); }
        userNavigated = true;
        if (focusedId !== item.id) {
            focusedId = item.id;
            travel.goTo(focusedIndex, offset);
        }
        forceActiveFocus(Qt.MouseFocusReason);
    }
    function step(delta: int): void {
        if (modeFocus) {
            const at = choices.findIndex(item => item.id === modePreview);
            modePreview = choices[(Math.max(0, at) + delta + choices.length) % choices.length].id;
            return;
        }
        if (schemes.length < 2) return;
        const origin = focusedIndex >= 0 ? focusedIndex : 0;
        userNavigated = true;
        const index = (origin + delta + schemes.length) % schemes.length;
        focusedId = schemes[index].id;
        travel.goTo(index, delta);
    }
    function toggleModeFocus(): void {
        if (!available) return;
        modeFocus = !modeFocus;
        normalizeMode();
        forceActiveFocus(Qt.OtherFocusReason);
    }
    function commit(): void {
        if (modeFocus) {
            if (available && modePreview !== selectedMode
                && typeof control.setTheme === "function" && control.setTheme(modePreview))
                modeFocus = false;
            else if (modePreview === selectedMode) modeFocus = false;
            return;
        }
        if (!canApply || !control || typeof control.selectScheme !== "function") return;
        const id = previewId;
        if (control.selectScheme(id)) {
            focusedId = id;
        }
    }

    focus: shown
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_Left: themePage.step(-1); break;
        case Qt.Key_Down:
        case Qt.Key_Right: themePage.step(1); break;
        case Qt.Key_Tab:
        case Qt.Key_Backtab: themePage.toggleModeFocus(); break;
        case Qt.Key_Return:
        case Qt.Key_Enter: themePage.commit(); break;
        case Qt.Key_Escape: themePage.backRequested(); break;
        default: return;
        }
        event.accepted = true;
    }
    WheelHandler {
        enabled: themePage.shown
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const angle = event.angleDelta.y || event.angleDelta.x;
            const pixel = event.pixelDelta.y || event.pixelDelta.x;
            const delta = angle || pixel;
            if (!delta) return;
            const threshold = angle ? 120 : 32;
            if (delta * themePage.wheelDelta < 0) themePage.wheelDelta = 0;
            themePage.wheelDelta += delta;
            if (Math.abs(themePage.wheelDelta) >= threshold) {
                themePage.step(themePage.wheelDelta < 0 ? 1 : -1);
                themePage.wheelDelta = 0;
            }
            event.accepted = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.padding
        spacing: 7
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 25
            spacing: 7
            Item {
                Layout.preferredWidth: 23
                Layout.preferredHeight: 23
                Glyph {
                    name: "left"; anchors.centerIn: parent; size: 18
                    color: backHover.hovered ? Theme.accent : Theme.muted
                }
                HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: themePage.backRequested() }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Back")
                Accessible.onPressAction: themePage.backRequested()
            }
            Text {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                text: I18n.tr("Appearance")
                color: Theme.text; font.family: Theme.displayFont
                font.pixelSize: 16; font.weight: Font.DemiBold; elide: Text.ElideRight
            }
            Text {
                visible: !themePage.compact && themePage.previewIndex >= 0
                text: I18n.number(themePage.previewIndex + 1) + " / " + I18n.number(themePage.schemes.length)
                color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
            }
            Item {
                id: modeControl
                Layout.preferredWidth: modeContent.implicitWidth + 12
                Layout.preferredHeight: 24
                visible: themePage.available
                Rectangle {
                    anchors.fill: parent; radius: 12
                    color: themePage.modeFocus || modeHover.hovered ? Theme.selectedCard : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                }
                RowLayout {
                    id: modeContent; anchors.centerIn: parent; spacing: 5
                    Glyph {
                        name: themePage.choices.find(item => item.id === (themePage.modeFocus ? themePage.modePreview : themePage.selectedMode))?.icon || "adjust"
                        size: 14; color: themePage.modeFocus ? Theme.accent : Theme.muted
                    }
                    Text {
                        text: themePage.modeLabel(themePage.modeFocus ? themePage.modePreview : themePage.selectedMode)
                        color: themePage.modeFocus ? Theme.accent : Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
                    }
                    Glyph { name: "chevronDown"; size: 10; color: Theme.muted }
                }
                HoverHandler { id: modeHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: themePage.toggleModeFocus() }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Display mode")
                Accessible.onPressAction: themePage.toggleModeFocus()
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.alpha(Theme.stroke, .7) }

        Item {
            id: carousel
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: themePage.schemes.length > 0
            clip: true
            readonly property real rowHeight: 34
            readonly property real gap: 3
            readonly property real heroHeight: Math.max(rowHeight,
                Math.min(120, height - (themePage.shortPanel ? 2 : 4) * (rowHeight + gap)))
            readonly property real fadeDepth: Math.min(72, Math.max(0, (height - heroHeight) / 2))
            function centerOffset(distance: real): real {
                const d = Math.abs(distance);
                const centerPitch = (heroHeight + rowHeight) / 2 + gap;
                const offset = d <= 1 ? d * centerPitch : centerPitch + (d - 1) * (rowHeight + gap);
                return distance < 0 ? -offset : offset;
            }

            Repeater {
                model: themePage.visible && themePage.schemes.length ? 7 : 0
                delegate: Item {
                    id: card
                    objectName: "theme-carousel-card"
                    required property int index
                    readonly property int virtualIndex: travel.virtualAt(index)
                    readonly property int actualIndex: travel.actualAt(virtualIndex)
                    readonly property real carouselDistance: virtualIndex - travel.position
                    readonly property real emphasis: Math.max(0, 1 - Math.abs(carouselDistance))
                    readonly property var scheme: actualIndex >= 0 ? themePage.schemes[actualIndex] : null
                    readonly property bool applied: !!scheme && scheme.id === themePage.schemeId
                    readonly property bool configured: !!scheme && scheme.id === themePage.configuredSchemeId
                    readonly property bool selected: !!scheme && scheme.id === themePage.previewId
                    readonly property bool centered: selected && Math.abs(carouselDistance) < .025
                    readonly property var colors: themePage.colorsFor(scheme)
                    readonly property color surface: themePage.surfaceFor(scheme)
                    readonly property color foreground: themePage.readableText(surface)
                    readonly property color accent: themePage.accentFor(scheme, colors)
                    width: carousel.width
                    height: carousel.rowHeight + (carousel.heroHeight - carousel.rowHeight) * emphasis
                    x: 0
                    y: (carousel.height - height) / 2 + carousel.centerOffset(carouselDistance)
                    visible: !!scheme && y + height > 0 && y < carousel.height
                    enabled: visible
                    z: 0

                    Loader {
                        anchors.fill: parent
                        active: !!card.scheme && Math.abs(card.carouselDistance) <= 1.25
                        visible: card.emphasis > .25
                        sourceComponent: ThemeHero {
                            title: themePage.nameFor(card.scheme)
                            colors: card.colors
                            surface: card.surface
                            textColor: card.foreground
                            mutedColor: Theme.mix(card.surface, card.foreground, .72)
                            accent: card.accent
                            statusText: themePage.statusFor(card.scheme)
                            artwork: themePage.wallpaperFor(card.scheme)
                            applied: card.applied
                            compact: themePage.compact
                            emphasis: card.emphasis
                        }
                    }
                    ThemeNeighbor {
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: carousel.rowHeight
                        scheme: card.scheme
                        title: themePage.nameFor(card.scheme)
                        colors: card.colors
                        applied: card.applied
                        configured: card.configured
                        hovered: pointer.containsMouse
                        opacity: Math.max(0, 1 - card.emphasis / .34)
                        visible: opacity > 0
                    }
                    Text {
                        objectName: "theme-carousel-title"
                        readonly property real titleScale: 2 / 3
                            + ((themePage.compact ? 5 / 6 : 1) - 2 / 3) * card.emphasis
                        readonly property real rightInset: (card.applied || card.configured ? 112 : 75) * (1 - card.emphasis)
                            + card.width * (themePage.compact ? .36 : .43) * card.emphasis
                        readonly property color movingSurface: Theme.mix(Theme.surface, card.surface,
                            Math.min(1, Math.max(0, (card.emphasis - .12) / .40)))
                        x: 26 - 13 * card.emphasis
                        y: (card.height - height) / 2 - (themePage.compact ? 17 : 19) * card.emphasis
                        width: Math.max(1, (card.width - x - rightInset) / titleScale)
                        text: themePage.nameFor(card.scheme)
                        textFormat: Text.PlainText
                        color: card.emphasis < .12
                            ? (card.applied || pointer.containsMouse ? Theme.text : Theme.muted)
                            : themePage.readableText(movingSurface)
                        font.family: Theme.displayFont
                        font.pixelSize: 18
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        transformOrigin: Item.Left
                        scale: titleScale
                    }
                    MouseArea {
                        id: pointer
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card.centered) themePage.commit();
                            else themePage.focusScheme(card.scheme, card.virtualIndex - travel.destination);
                        }
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: card.centered ? I18n.tr("Apply preview")
                        : card.scheme ? I18n.format("Color scheme %1", [themePage.nameFor(card.scheme)]) : ""
                    Accessible.onPressAction: {
                        if (card.centered) themePage.commit();
                        else themePage.focusScheme(card.scheme, card.virtualIndex - travel.destination);
                    }
                }
            }

            Rectangle {
                objectName: "theme-edge-fog-top"
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                height: carousel.fadeDepth
                visible: themePage.schemes.length > 1
                enabled: false; z: 1
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.surface }
                    GradientStop { position: .18; color: Qt.alpha(Theme.surface, .72) }
                    GradientStop { position: .44; color: Qt.alpha(Theme.surface, .38) }
                    GradientStop { position: .75; color: Qt.alpha(Theme.surface, .10) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.surface, 0) }
                }
            }
            Rectangle {
                objectName: "theme-edge-fog-bottom"
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: carousel.fadeDepth
                visible: themePage.schemes.length > 1
                enabled: false; z: 1
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Theme.surface, 0) }
                    GradientStop { position: .25; color: Qt.alpha(Theme.surface, .10) }
                    GradientStop { position: .56; color: Qt.alpha(Theme.surface, .38) }
                    GradientStop { position: .82; color: Qt.alpha(Theme.surface, .72) }
                    GradientStop { position: 1; color: Theme.surface }
                }
            }
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: !themePage.schemes.length
            Text {
                anchors.centerIn: parent
                width: parent.width - 12
                horizontalAlignment: Text.AlignHCenter
                text: themePage.schemeBusy || themePage.previewBusy ? I18n.tr("Loading...") : I18n.tr("No additional color schemes")
                color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            spacing: 4
            Text {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                text: themePage.modeFocus
                    ? "←→ " + I18n.format("Mode preview: %1", [themePage.modeLabel(themePage.modePreview)])
                        + " · " + I18n.tr("Enter Apply") + " · " + I18n.tr("Esc Back")
                    : (themePage.compact ? "↑↓ · " : I18n.tr("Scroll or use arrows") + " · ")
                        + I18n.tr("Enter Apply") + " · " + I18n.tr("Esc Back")
                        + (themePage.compact ? "" : " · " + I18n.tr("Tab Mode"))
                color: Theme.muted; font.family: Theme.bodyFont
                font.pixelSize: Theme.smallSize; elide: Text.ElideRight
            }
            Item {
                Layout.preferredWidth: settingsContent.implicitWidth
                Layout.preferredHeight: 22
                RowLayout {
                    id: settingsContent; anchors.centerIn: parent; spacing: 4
                    Glyph { name: "adjust"; size: 14; color: settingsHover.hovered ? Theme.accent : Theme.muted }
                    Text {
                        text: themePage.compact ? "Noctalia ↗" : I18n.tr("System settings ↗")
                        color: settingsHover.hovered ? Theme.accent : Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
                    }
                }
                HoverHandler { id: settingsHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: themePage.openPanel("settings") }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Noctalia palette and settings")
                Accessible.description: I18n.tr("Opens Noctalia")
                Accessible.onPressAction: themePage.openPanel("settings")
            }
        }
    }
}
