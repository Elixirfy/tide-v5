import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../config"

Rectangle {
    id: card
    required property var media
    property bool flat: false
    property int wheelSteps: 0
    readonly property string trackKey: media.title + "\n" + media.artist + "\n" + media.artwork
    readonly property bool progressSupported: media.available && (media.progressSupported ?? false)
    readonly property real progress: progressSupported ? Math.max(0, Math.min(1, media.progress)) : 0
    implicitHeight: 59
    function refreshProgress(): void {
        if (visible && enabled && progressSupported && typeof media.refreshProgress === "function")
            media.refreshProgress();
    }
    onVisibleChanged: {
        refreshProgress();
        if (!visible) {
            trackTransition.stop();
            content.opacity = 1;
        }
    }
    onEnabledChanged: refreshProgress()
    onProgressSupportedChanged: refreshProgress()
    Timer {
        running: card.visible && card.enabled && card.media.playing && card.progressSupported
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: card.refreshProgress()
    }
    radius: Math.max(0, Theme.radiusFor("expanded") - Theme.padding)
    color: cardHover.hovered && media.available ? Theme.card : flat ? "transparent" : Theme.subtleCard
    border.width: flat ? 0 : 1
    border.color: cardHover.hovered && media.canToggle
        ? Qt.tint(Theme.stroke, Qt.alpha(Theme.accent, 0.18)) : Theme.subtleCard
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    onTrackKeyChanged: { if (visible && enabled) trackTransition.restart(); }
    Accessible.role: Accessible.Button
    Accessible.name: media.available ? I18n.format(media.playing ? "Pause %1" : "Play %1", [media.title])
        : I18n.tr("No media player")
    Accessible.onPressAction: { if (media.canToggle) media.toggle(); }

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 6
        spacing: 9

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 3
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: card.media.available ? card.media.title : I18n.tr("No media playing")
                font.family: Theme.bodyFont
                font.pixelSize: Theme.bodySize
                font.weight: Font.DemiBold
                color: Theme.text
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: card.media.available ? card.media.artist : I18n.tr("No player available")
                font.family: Theme.bodyFont
                font.pixelSize: Theme.smallSize
                color: Theme.muted
                elide: Text.ElideRight
            }
            Rectangle {
                id: progressTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 3
                Layout.topMargin: 2
                visible: card.progressSupported
                radius: 1.5
                color: Theme.track
                Rectangle {
                    width: parent.width * card.progress
                    height: parent.height
                    radius: 1.5
                    color: Theme.accent
                    Behavior on width { enabled: card.visible && card.enabled; NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
                }
            }
        }

        ClippingRectangle {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            radius: 9
            color: Theme.card
            Glyph {
                name: card.media.available && card.media.canToggle
                    ? (card.media.playing ? "pause" : "play") : "music"
                anchors.centerIn: parent
                color: card.media.available ? Theme.accent : Theme.muted
            }
            Image {
                id: artworkImage
                anchors.fill: parent
                asynchronous: true
                // Release album art after outgoing fade, not while visible.
                source: card.visible ? card.media.artwork : ""
                sourceSize.width: 88
                sourceSize.height: 88
                fillMode: Image.PreserveAspectCrop
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            Rectangle {
                anchors.fill: parent
                opacity: cardHover.hovered && card.media.canToggle && artworkImage.status === Image.Ready ? 1 : 0
                color: Theme.mediaOverlay
                Glyph {
                    name: card.media.playing ? "pause" : "play"
                    anchors.centerIn: parent
                    color: Theme.mediaText
                }
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            Rectangle {
                width: 15
                height: 15
                radius: 6
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 3
                visible: artworkImage.status === Image.Ready && card.media.playing && !cardHover.hovered
                color: Theme.mediaOverlay
                Glyph { name: "music"; anchors.centerIn: parent; size: 10; color: Theme.accent }
            }
        }
    }

    NumberAnimation {
        id: trackTransition
        target: content
        property: "opacity"
        from: 0.48
        to: 1
        duration: Theme.motion
        easing.type: Easing.OutCubic
    }

    HoverHandler { id: cardHover; cursorShape: card.media.canToggle ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { enabled: card.media.canToggle; onTapped: card.media.toggle() }
    TapHandler { enabled: card.media.canNext; acceptedButtons: Qt.RightButton; onTapped: card.media.next() }
    TapHandler { enabled: card.media.canPrev; acceptedButtons: Qt.MiddleButton; onTapped: card.media.previous() }
    WheelHandler {
        enabled: card.media.available
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x;
            if (delta * card.wheelSteps < 0) card.wheelSteps = 0;
            card.wheelSteps += delta;
            if (Math.abs(card.wheelSteps) >= 120) {
                if (card.wheelSteps > 0) card.media.previous();
                else card.media.next();
                card.wheelSteps = 0;
            }
        }
    }
}
