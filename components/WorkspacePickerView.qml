import QtQuick
import QtQuick.Layouts
import "../config"

Item {
    id: picker
    required property var workspace
    required property bool shown
    signal backRequested
    signal workspaceSelected
    property int selection: 0

    function select(index: int): void {
        const desktop = workspace.desktops[index];
        if (desktop && workspace.switchTo(desktop.uuid)) workspaceSelected();
    }
    onShownChanged: {
        if (shown) {
            selection = Math.max(0, workspace.desktops.findIndex(d => d.uuid === workspace.current));
            Qt.callLater(() => picker.forceActiveFocus());
        }
    }
    Keys.onUpPressed: {
        if (workspace.desktops.length) selection = (selection + workspace.desktops.length - 1) % workspace.desktops.length;
    }
    Keys.onDownPressed: {
        if (workspace.desktops.length) selection = (selection + 1) % workspace.desktops.length;
    }
    Keys.onReturnPressed: select(selection)
    Keys.onEnterPressed: select(selection)
    onSelectionChanged: { if (list) list.positionViewAtIndex(selection, ListView.Contain); }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: Theme.padding; spacing: 8
        RowLayout {
            Layout.fillWidth: true
            ActionButton { glyph: "left"; hint: I18n.tr("Back"); buttonSize: 28; onClicked: picker.backRequested() }
            Text {
                Layout.fillWidth: true; text: I18n.tr("Workspaces"); color: Theme.text
                font.family: Theme.displayFont; font.pixelSize: 17; font.weight: Font.DemiBold
            }
            Text { text: I18n.format(workspace.desktops.length === 1 ? "%1 desktop" : "%1 desktops", [I18n.number(workspace.desktops.length)]); color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 11 }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.stroke }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 5; model: workspace.desktops
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool current: modelData.uuid === picker.workspace.current
                width: list.width; height: 53; radius: 12
                color: current ? Theme.selectedCard : picker.selection === index || hover.hovered ? Theme.card : Theme.subtleCard
                border.width: current ? 1 : 0; border.color: Qt.alpha(Theme.accent, .45)
                RowLayout {
                    anchors.fill: parent; anchors.margins: 9; spacing: 9
                    Rectangle {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 9
                        color: row.current ? Theme.accent : Theme.card
                        Text { anchors.centerIn: parent; text: I18n.number(row.index + 1); color: row.current ? Theme.accentInk : Theme.text; font.pixelSize: 15; font.weight: Font.DemiBold; font.family: Theme.displayFont }
                    }
                    Text {
                        Layout.fillWidth: true; text: row.modelData.name || I18n.format("Desktop %1", [I18n.number(row.index + 1)])
                        color: Theme.text; font.family: Theme.bodyFont; font.pixelSize: 13; elide: Text.ElideRight
                    }
                    Text { text: row.current ? I18n.tr("Active") : I18n.tr("Choose ›"); color: row.current ? Theme.accent : Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 11 }
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: { if (hovered) picker.selection = row.index; } }
                TapHandler { onTapped: picker.select(row.index) }
                Accessible.role: Accessible.Button
                Accessible.name: row.modelData.name || I18n.format("Desktop %1", [I18n.number(row.index + 1)])
                Accessible.onPressAction: picker.select(row.index)
            }
            Text { anchors.centerIn: parent; text: I18n.tr("Unable to read desktop list"); visible: !workspace.desktops.length; color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 12 }
        }
    }
}
