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
    property var privacyCaptures: []
    property bool privacyDetailsUnlocked: false
    readonly property real privacyHeight: Theme.privacyDetailHeight(privacyCaptures.length)
    readonly property bool showPrivacy: privacyCaptures.length > 0
        && height >= Theme.heightFor("expanded", false, false) + privacyHeight
    readonly property real contentHeight: Math.max(0, navigation.y - (showPrivacy ? privacyHeight : 0))
    required property var countdown
    signal calendarRequested
    signal controlRequested
    signal workspaceRequested
    signal launcherRequested
    signal timerRequested
    signal wallpaperRequested
    signal themeRequested
    readonly property bool compact: width < 470
    readonly property int clockWidth: compact ? 122 : 174

    Text {
        id: dateLabel
        x: Theme.padding + 3
        y: expanded.shown ? 65 : 56
        width: expanded.clockWidth - Theme.padding
        text: I18n.date(expanded.now, expanded.compact)
        font.family: Theme.bodyFont
        font.pixelSize: compact ? Theme.smallSize : Theme.labelSize
        color: dateHover.hovered ? Theme.accent : Theme.muted
        elide: Text.ElideRight
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        HoverHandler { id: dateHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: expanded.calendarRequested() }
        Accessible.role: Accessible.Button
        Accessible.name: I18n.tr("Open calendar")
        Accessible.onPressAction: expanded.calendarRequested()
    }

    Item {
        id: centerColumn
        x: expanded.clockWidth
        width: Math.max(0, rightColumn.x - x - 7)
        height: expanded.contentHeight
        visible: width >= 28
        readonly property bool mini: width < 54
        Column {
            visible: !centerColumn.mini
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
                    color: Theme.muted; font.pixelSize: Theme.smallSize; font.family: Theme.bodyFont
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
        OverviewButton {
            visible: centerColumn.mini
            anchors.centerIn: parent
            width: parent.width
            compact: true
            glyph: "workspace"
            label: expanded.workspace.desktops.findIndex(d => d.uuid === expanded.workspace.current) >= 0
                ? I18n.number(expanded.workspace.desktops.findIndex(d => d.uuid === expanded.workspace.current) + 1) : "—"
            hint: I18n.tr("Choose desktop")
            onClicked: expanded.workspaceRequested()
        }
    }

    Item {
        id: rightColumn
        anchors.right: parent.right
        anchors.rightMargin: Theme.padding
        width: Math.min(264, Math.max(126, (parent.width - expanded.clockWidth - Theme.padding) * (expanded.compact ? .83 : .75)))
        height: expanded.contentHeight
        MediaCard {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            flat: true
            media: expanded.media
        }
    }

    PrivacyDetails {
        objectName: "overview-privacy-details"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.padding
        anchors.rightMargin: Theme.padding
        y: navigation.y - height - 4
        captures: expanded.shown && expanded.showPrivacy ? expanded.privacyCaptures : []
        revealIdentity: expanded.shown && expanded.privacyDetailsUnlocked
        visible: captures.length > 0
    }

    RowLayout {
        id: navigation
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.padding
        anchors.rightMargin: Theme.padding
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        height: 38
        spacing: 5
        OverviewButton {
            objectName: "overview-search"
            Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: implicitWidth
            compact: expanded.compact
            glyph: "search"; label: I18n.tr("Search"); hint: I18n.tr("Open apps or calculator")
            onClicked: expanded.launcherRequested()
        }
        OverviewButton {
            objectName: "overview-wallpaper"
            Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: implicitWidth
            compact: expanded.compact
            glyph: "photo"; label: I18n.tr("Wallpaper")
            onClicked: expanded.wallpaperRequested()
        }
        OverviewButton {
            objectName: "overview-theme"
            Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: implicitWidth
            compact: expanded.compact
            glyph: "adjust"; label: I18n.tr("Theme"); hint: I18n.tr("Choose appearance")
            onClicked: expanded.themeRequested()
        }
        OverviewButton {
            objectName: "overview-timer"
            Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: implicitWidth
            compact: expanded.compact
            glyph: "timer"; label: expanded.countdown.running ? expanded.countdown.formatted : I18n.tr("Timer")
            hint: I18n.tr("Timer"); selected: expanded.countdown.running
            onClicked: expanded.timerRequested()
        }
        OverviewButton {
            objectName: "overview-workspace"
            Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: implicitWidth
            visible: !centerColumn.visible
            compact: expanded.compact
            glyph: "workspace"; label: I18n.tr("Desktops"); hint: I18n.tr("Choose desktop")
            onClicked: expanded.workspaceRequested()
        }
        StatusNode {
            objectName: "overview-controls"
            compact: expanded.compact
            Layout.preferredWidth: implicitWidth
            Layout.minimumWidth: implicitWidth
            Layout.preferredHeight: navigation.height
            battery: expanded.battery; network: expanded.network
            onClicked: expanded.controlRequested()
        }
    }

}
