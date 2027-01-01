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
    property bool primaryAvailable: true
    readonly property bool canToggle: enabled && primaryAvailable
    readonly property bool canOpen: enabled && (secondaryAvailable || primaryAvailable)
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
        opacity: tile.canOpen ? 1 : 0.65
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    RowLayout {
        anchors.fill: parent; anchors.margins: 8; spacing: 9
        Rectangle {
            id: circle
            enabled: tile.canToggle
            Layout.preferredWidth: 34; Layout.preferredHeight: 34
            radius: width / 2
            color: tile.selected ? Theme.accent : Theme.card
            opacity: tile.canToggle ? 1 : 0.7
            Glyph { anchors.centerIn: parent; name: tile.glyph; color: tile.selected ? Theme.accentInk : Theme.muted; size: 18 }
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            HoverHandler { id: iconHover; enabled: tile.canToggle; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: iconTap; enabled: tile.canToggle; onTapped: tile.clicked() }
            Accessible.role: Accessible.Button
            Accessible.name: tile.title
            Accessible.onPressAction: { if (tile.canToggle) tile.clicked(); }
        }
        Item {
            enabled: tile.canOpen
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0
            RowLayout {
                anchors.fill: parent; spacing: 4
                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: tile.title; color: tile.canOpen ? Theme.text : Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: tile.detail; color: Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize; elide: Text.ElideRight
                    }
                }
                Text {
                    text: "↗"; color: Theme.muted
                    font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
                    visible: tile.secondaryAvailable
                }
            }
            HoverHandler { id: labelHover; enabled: tile.canOpen; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                id: labelTap
                enabled: tile.canOpen
                onTapped: { if (tile.secondaryAvailable) tile.secondaryRequested(); else if (tile.canToggle) tile.clicked(); }
            }
            Accessible.role: Accessible.Button
            Accessible.name: tile.secondaryAvailable ? tile.secondaryHint : tile.title + (tile.detail ? ", " + tile.detail : "")
            Accessible.description: tile.secondaryAvailable ? I18n.tr("Opens Noctalia") : ""
            Accessible.onPressAction: { if (tile.enabled && tile.secondaryAvailable) tile.secondaryRequested(); else if (tile.canToggle) tile.clicked(); }
        }
    }
}
