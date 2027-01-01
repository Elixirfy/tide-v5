import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../config"

ClippingRectangle {
    id: card
    required property var media
    implicitHeight: 116
    radius: 15
    color: Theme.card
    readonly property bool progressSupported: media.available && (media.progressSupported ?? false)
    readonly property real progress: progressSupported ? Math.max(0, Math.min(1, media.progress)) : 0
    function refresh(): void {
        if (visible && enabled && progressSupported && typeof media.refreshProgress === "function") media.refreshProgress()
    }
    onVisibleChanged: refresh()
    onEnabledChanged: refresh()
    Timer {
        running: card.visible && card.enabled && card.media.playing && card.progressSupported
        repeat: true; interval: 1000; triggeredOnStart: true
        onTriggered: card.refresh()
    }
    Image {
        anchors.fill: parent
        source: card.visible ? card.media.artwork : ""
        asynchronous: true
        sourceSize: Qt.size(320, 180)
        fillMode: Image.PreserveAspectCrop
        opacity: status === Image.Ready ? .65 : 0
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.mediaOverlay }
            GradientStop { position: 1; color: Theme.mediaFade }
        }
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 10; spacing: 5
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Glyph { name: "music"; size: 13; color: Theme.mediaMuted }
            Text { Layout.fillWidth: true; text: I18n.tr("Now playing"); color: Theme.mediaMuted; font.pixelSize: Theme.smallSize; font.family: Theme.bodyFont }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                Text { Layout.fillWidth: true; text: card.media.title; elide: Text.ElideRight; color: Theme.mediaText; font.pixelSize: 18; font.weight: Font.DemiBold; font.family: Theme.displayFont }
                Text { Layout.fillWidth: true; text: card.media.artist; elide: Text.ElideRight; color: Theme.mediaMuted; font.pixelSize: Theme.labelSize; font.family: Theme.bodyFont }
            }
            ActionButton {
                glyph: card.media.playing ? "pause" : "play"; hint: I18n.tr("Play or pause")
                buttonSize: 39; cornerRadius: 20; selected: true; enabled: card.media.canToggle
                onClicked: card.media.toggle()
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 7
            ActionButton { glyph: "previous"; hint: I18n.tr("Previous track"); buttonSize: 23; enabled: card.media.canPrev; onClicked: card.media.previous() }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 4
                radius: 2; color: Theme.mediaTrack
                visible: card.progressSupported
                Rectangle { height: parent.height; width: parent.width * card.progress; radius: parent.radius; color: Theme.mediaText; Behavior on width { enabled: card.visible && card.enabled; NumberAnimation { duration: Theme.motion } } }
            }
            Item { Layout.fillWidth: true; visible: !card.progressSupported }
            ActionButton { glyph: "next"; hint: I18n.tr("Next track"); buttonSize: 23; enabled: card.media.canNext; onClicked: card.media.next() }
        }
    }
}
