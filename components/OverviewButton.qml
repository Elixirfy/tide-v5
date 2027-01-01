import QtQuick
import QtQuick.Controls
import "../config"

Button {
    id: button
    required property string glyph
    required property string label
    property string hint: label
    property bool compact: false
    property bool selected: false
    implicitHeight: 38
    implicitWidth: compact ? 68 : icon.width + caption.implicitWidth + 20
    padding: 3
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: hint
    Keys.onReturnPressed: event => {
        if (button.enabled) { button.clicked(); event.accepted = true; }
    }
    Keys.onEnterPressed: event => {
        if (button.enabled) { button.clicked(); event.accepted = true; }
    }
    background: Rectangle {
        radius: 10
        color: button.down ? Theme.pressedCard : button.selected ? Theme.selectedCard
            : button.hovered ? Theme.hoverCard : Theme.subtleCard
        border.width: button.activeFocus ? 1 : 0
        border.color: Theme.accent
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    contentItem: Item {
        readonly property real lineWidth: Math.min(width, icon.width + caption.implicitWidth + 5)
        Glyph {
            id: icon
            name: button.glyph
            size: 16
            x: button.compact ? (parent.width - width) / 2 : (parent.width - parent.lineWidth) / 2
            y: button.compact ? 0 : (parent.height - height) / 2
            color: button.selected ? Theme.accent : Theme.muted
        }
        Text {
            id: caption
            text: button.label
            textFormat: Text.PlainText
            x: button.compact ? 0 : icon.x + icon.width + 5
            y: button.compact ? parent.height - height : (parent.height - height) / 2
            width: button.compact ? parent.width : Math.max(0, parent.lineWidth - icon.width - 5)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            font.family: Theme.bodyFont
            font.pixelSize: Theme.labelSize
            font.weight: Font.Medium
            color: button.selected ? Theme.accent : Theme.text
        }
    }
}
