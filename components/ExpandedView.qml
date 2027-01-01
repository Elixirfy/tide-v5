import QtQuick
import QtQuick.Layouts
import "../config"

Item {
    id: expanded
    required property date now
    required property bool shown
    required property var workspace
    required property var media
    property var battery: null
    property var network: null
    required property var countdown
    signal calendarRequested
    signal controlRequested
    signal workspaceRequested
    signal launcherRequested
    signal timerRequested
    signal openPanel(string panel)
    readonly property bool compact: width < 470
    readonly property int clockWidth: compact ? 122 : 174

    Text {
        id: dateLabel
        x: Theme.padding + 3
        y: expanded.shown ? 65 : 56
        width: expanded.clockWidth - Theme.padding
        text: I18n.date(expanded.now, expanded.compact)
        font.family: Theme.bodyFont
        font.pixelSize: compact ? 11 : 12
        color: dateHover.hovered ? Theme.accent : Theme.muted
        elide: Text.ElideRight
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        HoverHandler { id: dateHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: expanded.calendarRequested() }
        Accessible.role: Accessible.Button
        Accessible.name: I18n.tr("Open calendar")
        Accessible.onPressAction: expanded.calendarRequested()
    }

    Row {
        x: Theme.padding + 2
        anchors.bottom: parent.bottom; anchors.bottomMargin: 13
        spacing: 6
        ActionButton {
            glyph: "search"; hint: I18n.tr("Open apps or calculator"); buttonSize: 26
            onClicked: expanded.launcherRequested()
        }
        ActionButton {
            glyph: "timer"; hint: I18n.tr("Timer"); buttonSize: 26
            selected: expanded.countdown.running
            onClicked: expanded.timerRequested()
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: expanded.countdown.running && !expanded.compact
            text: expanded.countdown.formatted
            color: Theme.accent; font.family: Theme.bodyFont; font.pixelSize: 11
        }
    }

    Item {
        id: centerColumn
        x: expanded.clockWidth
        width: Math.max(0, rightColumn.x - x - 7)
        height: parent.height
        visible: width >= 54
        Column {
            anchors.centerIn: parent
            spacing: 7
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                Glyph { name: "workspace"; size: 15; color: Theme.muted }
                Text {
                    text: "WS " + (expanded.workspace.desktops.findIndex(d => d.uuid === expanded.workspace.current) >= 0
                        ? I18n.number(expanded.workspace.desktops.findIndex(d => d.uuid === expanded.workspace.current) + 1) : "—")
                        + "/" + I18n.number(expanded.workspace.desktops.length)
                    color: Theme.muted; font.pixelSize: 11; font.family: Theme.bodyFont
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: expanded.workspaceRequested() }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Choose desktop")
                Accessible.onPressAction: expanded.workspaceRequested()
            }
            WorkspacePills {
                anchors.horizontalCenter: parent.horizontalCenter
                workspace: expanded.workspace
                width: Math.min(implicitWidth, Math.max(1, centerColumn.width))
            }
        }
    }

    ColumnLayout {
        id: rightColumn
        anchors.right: parent.right; anchors.rightMargin: Theme.padding
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(264, Math.max(126, (parent.width - expanded.clockWidth - Theme.padding) * (expanded.compact ? .83 : .75)))
        spacing: 9
        MediaCard {
            flat: true
            media: expanded.media
            Layout.fillWidth: true
            Layout.minimumWidth: 0
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
            ActionButton { glyph: "workspace"; hint: I18n.tr("Choose desktop"); buttonSize: 30; visible: !centerColumn.visible; onClicked: expanded.workspaceRequested() }
            ActionButton { glyph: "wallhaven"; hint: "Wallhaven"; buttonSize: 30; visible: !expanded.compact; onClicked: expanded.openPanel("wallhaven") }
            StatusNode {
                battery: expanded.battery; network: expanded.network
                onClicked: expanded.controlRequested()
            }
        }
    }
}
