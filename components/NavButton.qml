import QtQuick
import QtQuick.Controls
import "../config"

Button {
    id: button
    required property string glyph
    required property string label
    property string hint: label
    property bool selected: false
    property bool accented: false
    property bool quiet: false
    property bool keyboardAccessible: false
    property bool external: false
    implicitHeight: Theme.navigationHeight
    implicitWidth: icon.implicitWidth + caption.implicitWidth + 22
    leftPadding: 7
    rightPadding: 7
    topPadding: 0
    bottomPadding: 0
    focusPolicy: keyboardAccessible ? Qt.StrongFocus : Qt.NoFocus
    hoverEnabled: true
    Accessible.name: hint
    Keys.onReturnPressed: event => {
        if (button.keyboardAccessible && button.enabled) { button.clicked(); event.accepted = true; }
    }
    Keys.onEnterPressed: event => {
        if (button.keyboardAccessible && button.enabled) { button.clicked(); event.accepted = true; }
    }
    Accessible.description: external ? I18n.tr("Opens Noctalia") : ""
    background: Rectangle {
        radius: 9
        color: button.down ? Theme.pressedCard
            : button.selected || button.accented ? Theme.selectedCard
            : button.hovered ? Theme.hoverCard : button.quiet ? "transparent" : Theme.subtleCard
        border.width: button.selected || button.activeFocus ? 1 : 0
        border.color: button.activeFocus ? Theme.accent : Qt.tint(Theme.stroke, Qt.alpha(Theme.accent, 0.32))
        opacity: button.enabled ? 1 : 0.45
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    contentItem: Item {
        opacity: button.enabled ? 1 : 0.45
        Row {
            width: Math.min(parent.width, icon.implicitWidth + caption.implicitWidth + spacing)
            anchors.centerIn: parent
            spacing: 5
            Glyph {
                id: icon
                name: button.glyph
                size: 14
                color: button.selected || button.accented ? Theme.accent : Theme.muted
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                id: caption
                text: button.label
                width: Math.max(0, parent.width - icon.width - parent.spacing)
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
                color: button.selected ? Theme.accent : button.quiet && !button.hovered ? Theme.muted : Theme.text
                font.family: Theme.bodyFont
                font.pixelSize: Theme.smallSize
                font.weight: button.selected ? Font.DemiBold : Font.Normal
            }
        }
    }
}
