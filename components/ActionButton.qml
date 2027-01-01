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
    property bool keyboardAccessible: false
    property bool external: false
    property int buttonSize: 32
    property real cornerRadius: 10
    implicitWidth: label ? 84 : buttonSize
    implicitHeight: label ? 49 : buttonSize
    padding: 0
    hoverEnabled: true
    focusPolicy: keyboardAccessible ? Qt.StrongFocus : Qt.NoFocus
    Accessible.name: hint
    Keys.onReturnPressed: event => {
        if (button.keyboardAccessible && button.enabled) { button.clicked(); event.accepted = true; }
    }
    Keys.onEnterPressed: event => {
        if (button.keyboardAccessible && button.enabled) { button.clicked(); event.accepted = true; }
    }
    Accessible.description: external ? I18n.tr("Opens Noctalia") : ""
    background: Rectangle {
        radius: button.cornerRadius
        color: button.down ? Theme.pressedCard : button.selected ? Theme.selectedCard
            : button.hovered ? Theme.hoverCard : Theme.card
        border.width: button.selected || button.activeFocus ? 1 : 0
        border.color: button.activeFocus ? Theme.accent : Qt.tint(Theme.stroke, Qt.alpha(Theme.accent, 0.25))
        opacity: button.enabled ? 1 : 0.47
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    contentItem: ColumnLayout {
        spacing: 1
        opacity: button.enabled ? 1 : 0.48
        Row {
            Layout.alignment: Qt.AlignCenter
            spacing: 3
            Glyph {
                name: button.glyph
                size: button.label ? 18 : 17
                color: button.selected ? Theme.accent : Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: button.external
                text: "↗"
                font.family: Theme.bodyFont
                font.pixelSize: Theme.smallSize
                color: Theme.muted
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        Text {
            visible: button.label.length > 0
            text: button.label
            color: button.selected ? Theme.accent : Theme.muted
            font.family: Theme.bodyFont
            font.pixelSize: Theme.smallSize
            Layout.fillWidth: true; Layout.minimumWidth: 0
            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
        }
    }
}
