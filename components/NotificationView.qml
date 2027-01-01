import QtQuick
import QtQuick.Layouts
import "../config"

// Generic arrival cue only; plain text, no history or private content.
Item {
    id: notification
    required property string appName
    signal openRequested
    signal dismissRequested
    readonly property string safeAppName: String(appName || "").replace(/[\x00-\x1f\x7f]/g, " ").trim().slice(0, 80)

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theme.padding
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
                    radius: 14
                    color: Theme.selectedCard
                    Glyph {
                        anchors.centerIn: parent
                        name: "bell"
                        size: 20
                        color: Theme.accent
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Text {
                        Layout.fillWidth: true
                        text: I18n.tr("New notification")
                        textFormat: Text.PlainText
                        color: Theme.text
                        font.family: Theme.bodyFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: notification.safeAppName || I18n.tr("Open notification history")
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.family: Theme.bodyFont
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
                Glyph {
                    name: "right"
                    color: Theme.muted
                    size: 15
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
