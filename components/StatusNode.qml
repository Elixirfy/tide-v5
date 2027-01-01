import QtQuick
import QtQuick.Controls
import "../config"

Button {
    id: node
    property var battery: null
    property var network: null
    property bool compact: false
    implicitWidth: compact ? Math.max(statusRow.implicitWidth, caption.implicitWidth) + 12
        : statusRow.implicitWidth + caption.implicitWidth + 24
    implicitHeight: 33
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: I18n.tr("Open Control Center")
    background: Rectangle {
        radius: height / 2
        color: node.down ? Theme.pressedCard : node.hovered ? Theme.hoverCard : Theme.subtleCard
        border.width: 1
        border.color: node.activeFocus ? Theme.accent : Qt.alpha(Theme.accent, node.hovered ? 0.65 : 0.26)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    contentItem: Item {
        Row {
            id: statusRow
            x: node.compact ? (parent.width - width) / 2 : (parent.width - width - caption.implicitWidth - 7) / 2
            y: node.compact ? 2 : (parent.height - height) / 2
            spacing: 5
            Glyph {
                name: node.network?.wiredConnected ? "network" : "wifi"
                color: node.network?.connected || node.network?.wiredConnected ? Theme.accent : Theme.muted
                size: 15
                anchors.verticalCenter: parent.verticalCenter
            }
            BatteryStatus { battery: node.battery; anchors.verticalCenter: parent.verticalCenter }
        }
        Text {
            id: caption
            text: I18n.tr("Controls")
            x: node.compact ? (parent.width - width) / 2 : statusRow.x + statusRow.width + 7
            y: node.compact ? parent.height - height - 2 : (parent.height - height) / 2
            font.family: Theme.bodyFont
            font.pixelSize: node.compact ? Theme.smallSize : Theme.labelSize
            color: Theme.text
            font.weight: Font.Medium
        }
    }
}
