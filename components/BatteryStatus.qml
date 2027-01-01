import QtQuick
import "../config"

Item {
    id: gauge
    property var battery: null
    readonly property bool available: battery?.available ?? false
    readonly property int percent: available ? Math.max(0, Math.min(100, Math.round(battery.percent))) : 0
    implicitWidth: available ? 41 : 22
    implicitHeight: 19
    Rectangle {
        width: 35; height: 16; radius: 4
        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
        color: "transparent"
        border.width: 1
        border.color: gauge.available ? Theme.accent : Theme.muted
        visible: gauge.available
        Rectangle {
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 2
            height: 12; radius: 2
            width: 31 * gauge.percent / 100
            color: gauge.percent <= 15 && !(gauge.battery?.charging ?? false) ? Theme.negative
                : Qt.alpha(Theme.accent, (gauge.battery?.charging ?? false) ? 0.48 : 0.22)
        }
        Text {
            anchors.centerIn: parent; text: I18n.number(gauge.percent) + ((gauge.battery?.charging ?? false) ? "+" : "")
            font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize; font.weight: Font.DemiBold
            color: Theme.text
        }
    }
    Rectangle {
        x: 36; anchors.verticalCenter: parent.verticalCenter
        width: 2; height: 6; radius: 1
        color: Theme.accent; visible: gauge.available
    }
    Glyph {
        anchors.centerIn: parent; name: "battery"; size: 18
        color: Theme.muted; visible: !gauge.available
    }
    Accessible.name: gauge.available ? I18n.format("Battery %1 percent", [I18n.number(gauge.percent)]) : I18n.tr("Battery unavailable")
}
