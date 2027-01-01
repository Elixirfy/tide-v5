import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../config"

Item {
    id: notification
    required property string appName
    required property string title
    required property string body
    required property string desktopEntry
    required property string verifiedIcon
    signal openRequested
    signal dismissRequested

    readonly property string displayTitle: title || (body ? "" : I18n.tr("New notification"))
    readonly property real recommendedWidth: Math.max(248, Math.min(Theme.widthFor("notification"),
        Math.ceil(124 + Math.max(titleMetrics.advanceWidth, bodyMetrics.advanceWidth))))
    readonly property string iconSource: enabled ? localIcon(desktopEntry, appName, verifiedIcon) : ""

    function localIcon(desktop: string, label: string, verified: string): string {
        let entry = null;
        if (/^[A-Za-z0-9][A-Za-z0-9._+-]{0,119}$/.test(desktop) && !desktop.includes(".."))
            entry = DesktopEntries.byId(desktop.replace(/\.desktop$/, "")) || DesktopEntries.byId(desktop);
        if (!entry && /^[A-Za-z0-9][A-Za-z0-9._+-]{0,119}$/.test(label) && !label.includes(".."))
            entry = DesktopEntries.byId(label.replace(/\.desktop$/, ""));
        if (!entry && label) {
            const wanted = label.toLocaleLowerCase();
            const matches = DesktopEntries.applications.values.filter(item => item && !item.noDisplay
                && item.name && item.name.toLocaleLowerCase() === wanted);
            if (matches.length === 1) entry = matches[0];
        }
        const icon = entry?.icon || "";
        // Only a resolved installed desktop entry's theme token or local icon directory.
        if (/^[A-Za-z0-9][A-Za-z0-9._+-]{0,127}$/.test(icon) && !icon.includes(".."))
            return Quickshell.iconPath(icon, true);
        const home = Quickshell.env("HOME") || "";
        const data = Quickshell.env("XDG_DATA_HOME") || home + "/.local/share";
        const dirs = [data + "/icons/", home + "/.icons/", "/usr/share/icons/", "/usr/share/pixmaps/",
            "/usr/local/share/icons/", "/usr/local/share/pixmaps/"];
        return !!verified && icon === verified && icon.length <= 512 && icon.startsWith("/") && !icon.includes("..")
            && !/[\x00-\x1f\x7f:]/.test(icon) && /\.(?:png|svg)$/i.test(icon)
            && dirs.some(dir => dir.startsWith("/") && icon.startsWith(dir))
            ? Quickshell.iconPath(icon, true) : "";
    }

    TextMetrics {
        id: titleMetrics
        text: notification.displayTitle
        font: titleLabel.font
    }
    TextMetrics {
        id: bodyMetrics
        text: notification.body
        font: bodyLabel.font
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.padding
        anchors.rightMargin: Theme.padding
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 8
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            RowLayout {
                anchors.fill: parent
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 13
                    color: Theme.selectedCard
                    IconImage {
                        id: appIcon
                        objectName: "notification-app-icon"
                        anchors.centerIn: parent
                        width: 28; height: 28
                        source: notification.iconSource
                        backer.cache: false
                        visible: status === Image.Ready
                    }
                    Glyph {
                        anchors.centerIn: parent
                        name: "bell"
                        size: 20
                        color: Theme.accent
                        visible: appIcon.status !== Image.Ready
                    }
                    Accessible.role: Accessible.Graphic
                    Accessible.name: notification.appName
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 3
                    Text {
                        id: titleLabel
                        objectName: "notification-title"
                        Layout.fillWidth: true
                        text: notification.displayTitle
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        color: Theme.text
                        font.family: Theme.displayFont
                        font.pixelSize: Theme.idleClockSize
                        font.weight: Theme.idleClockWeight
                        font.letterSpacing: Theme.idleClockLetterSpacing
                        elide: Text.ElideRight
                    }
                    Text {
                        id: bodyLabel
                        objectName: "notification-body"
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: notification.body
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.family: Theme.displayFont
                        font.pixelSize: Theme.idleClockSize
                        font.weight: Theme.idleClockWeight
                        font.letterSpacing: Theme.idleClockLetterSpacing
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: notification.openRequested() }
            Accessible.role: Accessible.Button
            Accessible.name: I18n.tr("Open notification history")
            Accessible.onPressAction: notification.openRequested()
        }
        ActionButton {
            glyph: "close"
            hint: I18n.tr("Dismiss notification preview")
            buttonSize: 30
            cornerRadius: 15
            onClicked: notification.dismissRequested()
        }
    }
}
