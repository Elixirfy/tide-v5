import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../config"

FocusScope {
    id: wallpaper
    objectName: "island-wallpaper"
    required property bool shown
    property var control: null
    signal backRequested
    signal openPanel(string panel)
    readonly property var entries: control?.wallpapers ?? []
    readonly property bool available: control?.wallpaperAvailable ?? false
    readonly property bool busy: control?.wallpaperBusy ?? false
    readonly property string current: control?.wallpaperCurrent ?? ""
    property string focusedPath: ""
    readonly property int selection: entries.findIndex(entry => entry.path === focusedPath)
    readonly property var preview: selection >= 0 ? entries[selection] : null
    readonly property bool previewApplied: !!preview && preview.path === current
    readonly property bool canApply: available && !busy && !!preview && !previewApplied
    property bool userNavigated: false
    property var pathOrder: []
    property real wheelDelta: 0
    readonly property real visualPosition: travel.position
    readonly property int visualDestination: travel.destination
    readonly property bool carouselMoving: travel.moving
    CarouselMotion { id: travel; count: wallpaper.entries.length }
    readonly property bool compact: width < 590

    function initializeFocus(): void {
        if (!entries.length) { focusedPath = ""; return; }
        if (!userNavigated && entries.some(entry => entry.path === current)) {
            focusedPath = current; return;
        }
        if (entries.some(entry => entry.path === focusedPath)) return;
        focusedPath = entries.find(entry => entry.path === current)?.path || entries[0].path;
    }
    function reconcile(forceReset: bool): void {
        const paths = entries.map(entry => entry.path);
        const reordered = paths.length !== pathOrder.length
            || paths.some((path, index) => path !== pathOrder[index]);
        initializeFocus();
        // A new order invalidates the virtual coordinates. Read the new model
        // directly; selection's derived binding may still hold the old index.
        const index = paths.indexOf(focusedPath);
        pathOrder = paths;
        if (forceReset || reordered) travel.reset(index);
        else travel.sync(index);
    }
    function begin(): void {
        focusedPath = "";
        userNavigated = false;
        wheelDelta = 0;
        reconcile(true);
        if (control && typeof control.refreshWallpapers === "function") control.refreshWallpapers();
        Qt.callLater(() => { if (wallpaper.shown) wallpaper.forceActiveFocus(Qt.OtherFocusReason); });
    }
    onShownChanged: { if (shown) begin(); }
    onEntriesChanged: { if (shown) reconcile(false); }
    onCurrentChanged: { if (shown && !userNavigated) reconcile(false); }

    function focusEntry(entry, offset: int): void {
        const index = entry ? entries.findIndex(item => item.path === entry.path) : -1;
        if (index < 0) return;
        userNavigated = true;
        if (entry.path !== focusedPath) {
            focusedPath = entry.path;
            travel.goTo(index, offset);
        }
        forceActiveFocus(Qt.MouseFocusReason);
    }
    function step(delta: int): void {
        if (entries.length < 2) return;
        const at = Math.max(0, entries.findIndex(entry => entry.path === focusedPath));
        const index = (at + delta + entries.length) % entries.length;
        userNavigated = true;
        focusedPath = entries[index].path;
        travel.goTo(index, delta);
    }
    // Selected thumbnail is preview only; apply a verified entry explicitly.
    function apply(): void {
        const path = focusedPath;
        if (available && !busy && path && path !== current && entries.some(entry => entry.path === path))
            control.applyWallpaper(path);
    }
    function handleWheel(event): void {
        const angle = event.angleDelta.x || event.angleDelta.y;
        const pixel = event.pixelDelta.x || event.pixelDelta.y;
        const delta = angle || pixel;
        if (!delta) return;
        if (delta * wheelDelta < 0) wheelDelta = 0;
        wheelDelta += delta;
        if (Math.abs(wheelDelta) >= (angle ? 120 : 32)) {
            step(wheelDelta < 0 ? 1 : -1);
            wheelDelta = 0;
        }
        event.accepted = true;
    }

    focus: shown
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Up: wallpaper.step(-1); break;
        case Qt.Key_Right:
        case Qt.Key_Down: wallpaper.step(1); break;
        case Qt.Key_Return:
        case Qt.Key_Enter: wallpaper.apply(); break;
        case Qt.Key_Escape: wallpaper.backRequested(); break;
        default: return;
        }
        event.accepted = true;
    }
    WheelHandler {
        enabled: wallpaper.shown
        target: null; orientation: Qt.Vertical
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => wallpaper.handleWheel(event)
    }
    WheelHandler {
        enabled: wallpaper.shown
        target: null; orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => wallpaper.handleWheel(event)
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.padding
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 25
            spacing: 7
            Item {
                Layout.preferredWidth: 23; Layout.preferredHeight: 23
                Glyph { anchors.centerIn: parent; name: "left"; size: 18; color: backHover.hovered ? Theme.accent : Theme.muted }
                HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: wallpaper.backRequested() }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Back")
                Accessible.onPressAction: wallpaper.backRequested()
            }
            Text {
                Layout.fillWidth: true
                text: I18n.tr("Wallpaper"); color: Theme.text
                font.family: Theme.displayFont; font.pixelSize: 17; font.weight: Font.DemiBold
            }
            Text {
                text: wallpaper.busy ? I18n.tr("Loading...") : wallpaper.selection >= 0
                    ? I18n.number(wallpaper.selection + 1) + " / " + I18n.number(wallpaper.entries.length)
                    : I18n.format(wallpaper.entries.length === 1 ? "%1 local image" : "%1 local images", [I18n.number(wallpaper.entries.length)])
                color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
            }
            Item {
                Layout.preferredWidth: wallhavenContent.implicitWidth + 10; Layout.preferredHeight: 25
                RowLayout {
                    id: wallhavenContent; anchors.centerIn: parent; spacing: 4
                    Glyph { name: "wallhaven"; size: 16; color: wallHover.hovered ? Theme.accent : Theme.muted }
                    Text { text: "Wallhaven ↗"; color: wallHover.hovered ? Theme.accent : Theme.text; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize }
                }
                HoverHandler { id: wallHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: wallpaper.openPanel("wallhaven") }
                Accessible.role: Accessible.Button
                Accessible.name: "Wallhaven"
                Accessible.description: I18n.tr("Opens Noctalia")
                Accessible.onPressAction: wallpaper.openPanel("wallhaven")
            }
        }

        Item {
            id: carousel
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true
            readonly property real fadeDepth: width * (wallpaper.compact ? .24 : .225)
            readonly property real gap: 6
            readonly property real spaceForCards: Math.max(1, width - gap * (wallpaper.compact ? 2 : 4))
            readonly property real weight: wallpaper.compact ? 556 : 788
            readonly property real centerWidth: spaceForCards * 240 / weight
            readonly property real innerWidth: spaceForCards * 158 / weight
            readonly property real outerWidth: spaceForCards * 116 / weight
            readonly property real photoHeight: Math.max(1, Math.min(134, height - 24))
            readonly property real photoWidth: Math.max(1, centerWidth - 2)

            function widthAt(distance: real): real {
                const d = Math.abs(distance);
                if (d < 1) return centerWidth + (innerWidth - centerWidth) * d;
                if (d < 2) return innerWidth + (outerWidth - innerWidth) * (d - 1);
                return outerWidth;
            }
            function centerOffset(distance: real): real {
                const d = Math.abs(distance);
                const first = (centerWidth + innerWidth) / 2 + gap;
                const second = (innerWidth + outerWidth) / 2 + gap;
                const offset = d <= 1 ? first * d
                    : d <= 2 ? first + second * (d - 1)
                    : first + second + (outerWidth + gap) * (d - 2);
                return distance < 0 ? -offset : offset;
            }

            Repeater {
                model: wallpaper.visible && wallpaper.entries.length ? 7 : 0
                delegate: Item {
                    id: card
                    objectName: "wallpaper-carousel-card"
                    required property int index
                    readonly property int virtualIndex: travel.virtualAt(index)
                    readonly property int actualIndex: travel.actualAt(virtualIndex)
                    readonly property var entry: actualIndex >= 0 ? wallpaper.entries[actualIndex] : null
                    readonly property real carouselDistance: virtualIndex - travel.position
                    readonly property real distance: Math.abs(carouselDistance)
                    readonly property real emphasis: Math.max(0, 1 - distance)
                    readonly property real visualScale: Math.max(.15, Math.min(1,
                        (width - 2) * (1 - Math.min(2, distance) * .085) / carousel.photoWidth))
                    width: carousel.widthAt(carouselDistance)
                    height: carousel.height
                    x: (carousel.width - width) / 2 + carousel.centerOffset(carouselDistance)
                    visible: !!entry && x + width > 0 && x < carousel.width
                    enabled: visible

                    Loader {
                        anchors.fill: parent
                        active: !!card.entry && card.distance < (wallpaper.compact ? 2.1 : 3.1)
                        sourceComponent: Item {
                            ClippingRectangle {
                                id: picture
                                width: carousel.photoWidth
                                height: carousel.photoHeight
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -9
                                scale: card.visualScale
                                radius: 12; color: Theme.card
                                border.width: 2
                                border.color: Theme.mix(Theme.stroke, Theme.accent, card.emphasis)
                                Image {
                                    anchors.fill: parent
                                    source: card.entry?.url || ""
                                    sourceSize: Qt.size(384,216)
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectCrop
                                    opacity: status === Image.Ready ? 1 : 0
                                }
                            }
                            Text {
                                width: parent.width - 3
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (parent.height + picture.height * card.visualScale) / 2 - 4
                                text: card.entry?.name || ""
                                textFormat: Text.PlainText
                                horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                color: Theme.mix(Theme.muted, Theme.text, card.emphasis)
                                font.family: Theme.bodyFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                scale: .83 + .17 * card.emphasis
                            }
                        }
                    }
                    HoverHandler {
                        enabled: !!card.entry
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        enabled: !!card.entry
                        onTapped: wallpaper.focusEntry(card.entry, card.virtualIndex - travel.destination)
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: card.entry ? I18n.format("Choose wallpaper %1", [card.entry.name]) : ""
                    Accessible.onPressAction: { if (card.entry) wallpaper.focusEntry(card.entry, card.virtualIndex - travel.destination); }
                }
            }

            Rectangle {
                objectName: "wallpaper-edge-fog-left"
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: carousel.fadeDepth
                visible: wallpaper.entries.length > 1
                enabled: false; z: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.surface }
                    GradientStop { position: .18; color: Qt.alpha(Theme.surface, .72) }
                    GradientStop { position: .44; color: Qt.alpha(Theme.surface, .38) }
                    GradientStop { position: .75; color: Qt.alpha(Theme.surface, .10) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.surface, 0) }
                }
            }
            Rectangle {
                objectName: "wallpaper-edge-fog-right"
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: carousel.fadeDepth
                visible: wallpaper.entries.length > 1
                enabled: false; z: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(Theme.surface, 0) }
                    GradientStop { position: .25; color: Qt.alpha(Theme.surface, .10) }
                    GradientStop { position: .56; color: Qt.alpha(Theme.surface, .38) }
                    GradientStop { position: .82; color: Qt.alpha(Theme.surface, .72) }
                    GradientStop { position: 1; color: Theme.surface }
                }
            }
            Text {
                anchors.centerIn: parent; width: parent.width - 8
                horizontalAlignment: Text.AlignHCenter
                visible: !wallpaper.entries.length
                text: wallpaper.busy ? I18n.tr("Reading wallpapers...") : I18n.tr("No images in the Noctalia folder.")
                color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        RowLayout {
            Layout.fillWidth: true; Layout.preferredHeight: 25; spacing: 7
            Text {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                text: (wallpaper.compact ? "← →" : I18n.tr("Scroll or use arrows"))
                    + " · " + I18n.tr("Esc Back")
                color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
                elide: Text.ElideRight
            }
            Text {
                visible: !!wallpaper.preview
                text: wallpaper.previewApplied ? I18n.tr("Applied") : I18n.tr("Preview")
                color: wallpaper.previewApplied ? Theme.accent : Theme.muted
                font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
            }
            Item {
                Layout.preferredWidth: applyContent.implicitWidth + 12
                Layout.preferredHeight: 25
                enabled: wallpaper.canApply
                opacity: enabled ? 1 : .45
                Rectangle {
                    anchors.fill: parent; radius: 12
                    color: applyHover.hovered ? Theme.hoverCard : Theme.subtleCard
                    opacity: 1
                }
                RowLayout {
                    id: applyContent; anchors.centerIn: parent; spacing: 4
                    Glyph { name: "right"; size: 12; color: Theme.accent }
                    Text { text: I18n.tr("Enter Apply"); color: Theme.text; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize }
                }
                HoverHandler { id: applyHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: wallpaper.apply() }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Apply")
                Accessible.onPressAction: wallpaper.apply()
            }
            Item {
                Layout.preferredWidth: fallbackContent.implicitWidth
                Layout.preferredHeight: 25
                RowLayout {
                    id: fallbackContent; anchors.centerIn: parent; spacing: 4
                    Glyph { name: "photo"; size: 13; color: fallbackHover.hovered ? Theme.accent : Theme.muted }
                    Text {
                        text: "Noctalia ↗"
                        color: fallbackHover.hovered ? Theme.accent : Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
                    }
                }
                HoverHandler { id: fallbackHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: wallpaper.openPanel("wallpaper") }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Open Noctalia wallpaper picker")
                Accessible.description: I18n.tr("Opens Noctalia")
                Accessible.onPressAction: wallpaper.openPanel("wallpaper")
            }
        }
    }
}
