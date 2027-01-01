import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Networking
import Quickshell.Bluetooth
import "../config"
import "../state"

Item {
    id: panel
    required property var audio
    required property var brightness
    required property var media
    required property bool pinned
    property var network: null
    property var battery: null
    property var control: null
    signal pinRequested
    signal backRequested
    signal launcherRequested
    signal timerRequested
    signal openPanel(string panel)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool wifiAvailable: network ? network.wifiAvailable : Networking.wifiHardwareEnabled
    readonly property bool wifiEnabled: network ? network.wifiEnabled : Networking.wifiEnabled
    readonly property bool wifiToggleAvailable: wifiAvailable && (network ? network.wifiHardwareEnabled : Networking.wifiHardwareEnabled)
    readonly property bool dndAvailable: control?.dndAvailable ?? false
    readonly property bool nightAvailable: control?.nightLightAvailable ?? false

    function refresh(): void {
        if (visible && enabled && control && typeof control.refreshStatus === "function")
            control.refreshStatus();
    }
    onVisibleChanged: refresh()
    onEnabledChanged: refresh()
    onControlChanged: refresh()

    ActionButton {
        x: Theme.padding; y: 13; buttonSize: 28; cornerRadius: 14
        glyph: "left"; hint: I18n.tr("Back")
        onClicked: panel.backRequested()
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: Theme.padding
        y: 12; spacing: 7
        Glyph {
            anchors.verticalCenter: parent.verticalCenter; size: 16
            name: panel.network?.wiredConnected ? "network" : "wifi"
            color: panel.network?.connected ? Theme.accent : Theme.muted
        }
        BatteryStatus { anchors.verticalCenter: parent.verticalCenter; battery: panel.battery }
        ActionButton {
            glyph: panel.audio.micMuted ? "micOff" : "mic"; buttonSize: 29; hint: I18n.tr("Toggle microphone")
            selected: panel.audio.micAvailable && !panel.audio.micMuted; enabled: panel.audio.micAvailable
            onClicked: panel.audio.toggleMic()
        }
        ActionButton {
            glyph: "moon"; buttonSize: 29; hint: I18n.tr("Night Light")
            selected: panel.control?.nightLightEnabled ?? false; enabled: panel.nightAvailable
            onClicked: panel.control.toggleNightLight()
        }
        ActionButton {
            glyph: panel.pinned ? "pinned" : "pin"; buttonSize: 29
            hint: panel.pinned ? I18n.tr("Unpin Control Center") : I18n.tr("Pin Control Center")
            selected: panel.pinned; onClicked: panel.pinRequested()
        }
    }

    Flickable {
        id: scroll
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: parent.top; anchors.topMargin: 51
        anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.padding
        anchors.leftMargin: Theme.padding; anchors.rightMargin: Theme.padding
        clip: true; contentWidth: width; contentHeight: contents.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        onVisibleChanged: { if (!visible) contentY = 0; }

        ColumnLayout {
            id: contents
            width: scroll.width
            spacing: 9

            GridLayout {
                Layout.fillWidth: true
                columns: 2; rowSpacing: 7; columnSpacing: 7
                HardwareTile {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    glyph: "wifi"; title: "Wi-Fi"
                    detail: panel.network?.ssid || (!panel.wifiToggleAvailable ? I18n.tr("Unavailable") : panel.wifiEnabled ? I18n.tr("On") : I18n.tr("Off"))
                    selected: panel.wifiEnabled; primaryAvailable: panel.wifiToggleAvailable
                    secondaryAvailable: panel.control?.available ?? false
                    secondaryHint: I18n.tr("Open network settings")
                    onSecondaryRequested: panel.openPanel("network")
                    onClicked: {
                        if (panel.network) panel.network.toggleWifi();
                        else Networking.wifiEnabled = !Networking.wifiEnabled;
                    }
                }
                HardwareTile {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    glyph: "bluetooth"; title: "Bluetooth"
                    detail: panel.adapter ? (panel.adapter.enabled ? I18n.tr("On") : I18n.tr("Off")) : I18n.tr("Unavailable")
                    primaryAvailable: panel.adapter !== null; selected: panel.adapter?.enabled ?? false
                    secondaryAvailable: panel.control?.available ?? false
                    secondaryHint: I18n.tr("Open Bluetooth settings")
                    onSecondaryRequested: panel.openPanel("bluetooth")
                    onClicked: { if (panel.adapter) panel.adapter.enabled = !panel.adapter.enabled; }
                }
                HardwareTile {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    glyph: panel.audio.muted ? "muted" : "volume"; title: I18n.tr("Audio")
                    detail: panel.audio.deviceName || (panel.audio.available ? (panel.audio.muted ? I18n.tr("Muted") : I18n.tr("Speakers")) : I18n.tr("Unavailable"))
                    selected: panel.audio.available && !panel.audio.muted; primaryAvailable: panel.audio.available
                    secondaryAvailable: panel.control?.available ?? false
                    secondaryHint: I18n.tr("Open audio settings")
                    onSecondaryRequested: panel.openPanel("audio")
                    onClicked: panel.audio.toggleMute()
                }
                HardwareTile {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    glyph: "minusCircle"; title: I18n.tr("Do Not Disturb")
                    detail: panel.dndAvailable ? (panel.control.dndEnabled ? I18n.tr("On") : I18n.tr("Off")) : I18n.tr("Unavailable")
                    primaryAvailable: panel.dndAvailable; selected: panel.control?.dndEnabled ?? false
                    onClicked: panel.control.toggleDnd()
                }

            }

            Switch {
                id: notificationToggle
                objectName: "islandNotificationToggle"
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                enabled: NotificationPreference.canToggle
                checked: NotificationPreference.enabled
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                leftPadding: 10
                rightPadding: 58
                topPadding: 5
                bottomPadding: 5
                Accessible.name: I18n.tr("Island notification previews")
                Accessible.description: I18n.tr("Island only")
                function applyToggle(value: bool): void {
                    if (NotificationPreference.setEnabled(value))
                        IslandState.notePanelKeyboardActivity("controlCenter");
                }
                onToggled: applyToggle(checked)
                Keys.onReturnPressed: event => {
                    applyToggle(!NotificationPreference.enabled);
                    event.accepted = true;
                }
                Keys.onEnterPressed: event => {
                    applyToggle(!NotificationPreference.enabled);
                    event.accepted = true;
                }
                background: Rectangle {
                    radius: 12
                    color: notificationToggle.down ? Theme.pressedCard
                        : notificationToggle.hovered ? Theme.hoverCard : Theme.subtleCard
                    border.width: notificationToggle.activeFocus ? 1 : 0
                    border.color: Theme.accent
                }
                contentItem: RowLayout {
                    spacing: 9
                    Glyph {
                        name: notificationToggle.checked ? "bell" : "bellOff"
                        size: 20
                        color: notificationToggle.checked ? Theme.accent : Theme.muted
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: I18n.tr("Island notification previews")
                            color: Theme.text
                            font.family: Theme.bodyFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: !Config.enableNotificationIsland ? I18n.tr("Disabled in config")
                                : !NotificationPreference.ready ? I18n.tr("Loading preference")
                                : (notificationToggle.checked ? I18n.tr("On") : I18n.tr("Off")) + " · "
                                  + (NotificationPreference.storageError ? I18n.tr("Preference not saved") : I18n.tr("Island only"))
                            color: NotificationPreference.storageError ? Theme.negative : Theme.muted
                            font.family: Theme.bodyFont
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }
                indicator: Rectangle {
                    x: notificationToggle.width - width - 10
                    y: (notificationToggle.height - height) / 2
                    width: 38; height: 22; radius: height / 2
                    color: notificationToggle.checked ? Theme.accent : Theme.track
                    opacity: notificationToggle.enabled ? 1 : 0.55
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Rectangle {
                        y: 3
                        x: notificationToggle.checked ? parent.width - width - 3 : 3
                        width: 16; height: width; radius: 8
                        color: notificationToggle.checked ? Theme.accentInk : Theme.text
                        Behavior on x { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                    }
                }
            }

            PillSlider {
                Layout.fillWidth: true
                enabled: panel.audio.available; opacity: enabled ? 1 : 0.55
                caption: I18n.tr("Volume"); glyph: panel.audio.muted ? "muted" : "volume"
                level: panel.audio.volume
                onAdjusted: value => panel.audio.setVolume(value)
            }
            PillSlider {
                Layout.fillWidth: true
                visible: panel.brightness.available
                caption: I18n.tr("Brightness"); glyph: "sun"; level: panel.brightness.level
                onAdjusted: value => panel.brightness.setLevel(value)
            }
            FullMediaCard {
                Layout.fillWidth: true; visible: panel.media.available
                media: panel.media
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.stroke }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text { Layout.fillWidth: true; text: I18n.tr("Notifications"); color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 11 }
                Text {
                    text: I18n.tr("Open center  ›"); color: noticeHover.hovered ? Theme.accent : Theme.text
                    font.family: Theme.bodyFont; font.pixelSize: 11
                    HoverHandler { id: noticeHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: panel.openPanel("notifications") }
                    Accessible.role: Accessible.Button
                    Accessible.name: I18n.tr("Open Notification Center")
                    Accessible.onPressAction: panel.openPanel("notifications")
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: panel.media.available ? 94 : 118; radius: 12; color: Theme.subtleCard
                Column {
                    anchors.centerIn: parent; spacing: 7
                    Rectangle {
                        width: 42; height: width; radius: width / 2
                        anchors.horizontalCenter: parent.horizontalCenter; color: Theme.card
                        Glyph { anchors.centerIn: parent; name: "bell"; size: 21; color: Theme.muted }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.tr("Notification Center"); color: Theme.text
                        font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.DemiBold
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.tr("Open history in Noctalia"); color: Theme.muted
                        font.family: Theme.bodyFont; font.pixelSize: 10
                    }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: panel.openPanel("notifications") }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Noctalia notification history")
                Accessible.onPressAction: panel.openPanel("notifications")
            }

        }
    }
}
