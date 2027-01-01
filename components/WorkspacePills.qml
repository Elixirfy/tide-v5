import QtQuick
import QtQuick.Layouts
import "../config"

Flickable {
    id: strip
    required property var workspace
    readonly property int activeIndex: workspace.desktops.findIndex(desktop => desktop.uuid === workspace.current)
    implicitWidth: Math.min(pills.implicitWidth, 160)
    implicitHeight: 25
    contentWidth: pills.implicitWidth
    contentHeight: height
    clip: true
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentWidth > width

    function revealActive(): void {
        const pill = workspaces.itemAt(activeIndex);
        if (!pill) return;
        if (pill.x < contentX) contentX = pill.x;
        else if (pill.x + pill.width > contentX + width) contentX = Math.max(0, pill.x + pill.width - width);
    }
    onActiveIndexChanged: revealActiveTimer.restart()
    onWidthChanged: revealActiveTimer.restart()
    Timer { id: revealActiveTimer; interval: Theme.motion + 20; onTriggered: strip.revealActive() }

    RowLayout {
        id: pills
        height: strip.height
        spacing: 2
        Repeater {
            id: workspaces
            model: strip.workspace.desktops
            delegate: Item {
                id: pill
                required property var modelData
                readonly property bool selected: modelData.uuid === strip.workspace.current
                Layout.preferredWidth: selected ? 29 : 19
                Layout.preferredHeight: 25
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Accessible.onPressAction: strip.workspace.switchTo(modelData.uuid)

                Behavior on Layout.preferredWidth {
                    NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: pill.selected ? Math.max(8, pill.width - 5) : hovered.hovered ? 11 : 7
                    height: 7
                    radius: height / 2
                    color: pill.selected ? Theme.accent : hovered.hovered ? Theme.muted : Theme.track
                    border.width: pill.selected ? 0 : 1
                    border.color: hovered.hovered ? Theme.muted : Theme.stroke
                    Behavior on width { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                }
                HoverHandler { id: hovered; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: strip.workspace.switchTo(pill.modelData.uuid) }
            }
        }
    }
}
