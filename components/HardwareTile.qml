import QtQuick
import QtQuick.Layouts
import "../config"

// Icon toggles device; label/chevron opens settings, never disconnects.
Item {
    id: tile
    required property string glyph
    required property string title
    property string detail: ""
    property bool selected: false
    property bool secondaryAvailable: false
    property string secondaryHint: ""
    signal clicked()
    signal secondaryRequested()
    implicitHeight: 56
    implicitWidth: 160
    Rectangle {
        anchors.fill: parent
        radius: 14
        color: iconTap.pressed || labelTap.pressed ? Theme.pressedCard
            : iconHover.hovered || labelHover.hovered ? Theme.hoverCard : Theme.subtleCard
        opacity: tile.enabled ? 1 : 0.65
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    RowLayout {
        anchors.fill: parent; anchors.margins: 8; spacing: 9
        Rectangle {
            id: circle
            Layout.preferredWidth: 34; Layout.preferredHeight: 34
            radius: width / 2
            color: tile.selected ? Theme.accent : Theme.card
            opacity: tile.enabled ? 1 : 0.7
            Glyph { anchors.centerIn: parent; name: tile.glyph; color: tile.selected ? Theme.accentInk : Theme.muted; size: 18 }
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            HoverHandler { id: iconHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: iconTap; onTapped: tile.clicked() }
            Accessible.role: Accessible.Button
            Accessible.name: tile.title
            Accessible.onPressAction: tile.clicked()
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0
            RowLayout {
                anchors.fill: parent; spacing: 4
                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: tile.title; color: tile.enabled ? Theme.text : Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: tile.detail; color: Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: 10; elide: Text.ElideRight
                    }
                }
                Glyph {
                    name: "right"; size: 11; color: Theme.muted
                    visible: tile.secondaryAvailable
                }
            }
            HoverHandler { id: labelHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                id: labelTap
                onTapped: { if (tile.secondaryAvailable) tile.secondaryRequested(); else tile.clicked(); }
            }
            Accessible.role: Accessible.Button
            Accessible.name: tile.secondaryAvailable ? tile.secondaryHint : tile.title + (tile.detail ? ", " + tile.detail : "")
            Accessible.onPressAction: { if (tile.secondaryAvailable) tile.secondaryRequested(); else tile.clicked(); }
        }
    }
}
