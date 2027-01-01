import QtQuick
import QtQuick.Layouts
import "../config"

RowLayout {
    id: nav
    required property string currentPage
    required property var countdown
    signal choose(string page)
    property real wheelDelta: 0
    readonly property bool compact: width < 355
    readonly property var pages: [
        { id: "expanded", icon: "home", label: I18n.tr("Overview"), short: I18n.tr("Home") },
        { id: "calendar", icon: "calendar", label: I18n.tr("Calendar"), short: I18n.tr("Calendar") },
        { id: "timer", icon: "timer", label: countdown.running ? countdown.formatted : I18n.tr("Timer"), short: countdown.running ? countdown.formatted : I18n.tr("Time") },
        { id: "controlCenter", icon: "adjust", label: I18n.tr("Controls"), short: I18n.tr("System") }
    ]
    spacing: 5

    Repeater {
        model: nav.pages
        delegate: NavButton {
            required property var modelData
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            glyph: modelData.icon
            label: nav.compact ? modelData.short : modelData.label
            hint: modelData.label
            selected: nav.currentPage === modelData.id
            quiet: true
            onClicked: nav.choose(modelData.id)
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: wheel => {
            if (cooldown.running) return;
            const delta = wheel.angleDelta.x || wheel.angleDelta.y;
            if (delta * nav.wheelDelta < 0) nav.wheelDelta = 0;
            nav.wheelDelta += delta;
            if (Math.abs(nav.wheelDelta) < 120) return;
            const index = nav.pages.findIndex(page => page.id === nav.currentPage);
            if (index >= 0) {
                const step = nav.wheelDelta < 0 ? 1 : -1;
                nav.choose(nav.pages[(index + step + nav.pages.length) % nav.pages.length].id);
            }
            nav.wheelDelta = 0;
            cooldown.restart();
        }
    }

    Timer { id: cooldown; interval: 220 }
}
