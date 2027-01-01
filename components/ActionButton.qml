import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../config"

Button {
    id: button
    required property string glyph
    property string label: ""
    property string hint: label
    property bool selected: false
    property int buttonSize: 32
    property real cornerRadius: 10
    implicitWidth: label ? 84 : buttonSize
    implicitHeight: label ? 49 : buttonSize
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    Accessible.name: hint
    background: Rectangle {
        radius: button.cornerRadius
        color: button.down ? Theme.pressedCard : button.selected ? Theme.selectedCard
            : button.hovered ? Theme.hoverCard : Theme.card
        border.width: button.selected ? 1 : 0
        border.color: Qt.tint(Theme.stroke, Qt.alpha(Theme.accent, 0.25))
        opacity: button.enabled ? 1 : 0.47
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    contentItem: ColumnLayout {
        spacing: 1
        opacity: button.enabled ? 1 : 0.48
        Glyph {
            name: button.glyph
            size: button.label ? 18 : 17
            color: button.selected ? Theme.accent : Theme.text
            Layout.alignment: Qt.AlignCenter
        }
        Text {
            visible: button.label.length > 0
            text: button.label
            color: button.selected ? Theme.accent : Theme.muted
            font.family: Theme.bodyFont
            font.pixelSize: 10
            Layout.alignment: Qt.AlignCenter
        }
    }
}
