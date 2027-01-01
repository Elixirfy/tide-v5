import QtQuick
import QtQuick.Controls
import "../config"

Button {
    id: node
    property var battery: null
    property var network: null
    property bool compact: false
    implicitWidth: statusRow.implicitWidth + 20
    implicitHeight: 33
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    Accessible.name: I18n.tr("Open Control Center")
    background: Rectangle {
        radius: height / 2
        color: node.down ? Theme.pressedCard : node.hovered ? Theme.hoverCard : Theme.subtleCard
        border.width: 1
        border.color: Qt.alpha(Theme.accent, node.hovered ? 0.65 : 0.26)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    contentItem: Item {
        Row {
            id: statusRow
            anchors.centerIn: parent
            spacing: 7
            Glyph {
                name: node.network?.wiredConnected ? "network" : "wifi"
                color: node.network?.connected || node.network?.wiredConnected ? Theme.accent : Theme.muted
                size: 15
                anchors.verticalCenter: parent.verticalCenter
            }
            BatteryStatus { battery: node.battery; anchors.verticalCenter: parent.verticalCenter }
            Glyph { name: "chevronDown"; size: 12; anchors.verticalCenter: parent.verticalCenter; color: Theme.muted }
        }
    }
}
