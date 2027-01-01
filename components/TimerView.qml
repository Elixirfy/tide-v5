import QtQuick
import QtQuick.Layouts
import "../config"

Item {
    id: view
    required property var countdown

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.padding
        anchors.bottomMargin: 8
        spacing: 8

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: I18n.tr("TIMER")
            font.family: Theme.bodyFont
            font.pixelSize: Theme.smallSize
            font.letterSpacing: 2
            color: Theme.muted
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: view.countdown.formatted
            font.family: Theme.displayFont
            font.pixelSize: 48
            font.weight: Font.DemiBold
            color: view.countdown.running ? Theme.accent : Theme.text
            Behavior on color { ColorAnimation { duration: Theme.fast } }
        }
        Rectangle {
            id: track
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            radius: 2
            color: Theme.card
            Rectangle {
                height: parent.height
                radius: 2
                width: track.width * Math.max(0, view.countdown.remainingSeconds / view.countdown.durationSeconds)
                color: Theme.accent
                Behavior on width { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [1, 5, 15, 25]
                delegate: NavButton {
                    required property int modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    glyph: "timer"
                    label: I18n.format("%1 min", [I18n.number(modelData)])
                    selected: view.countdown.durationSeconds === modelData * 60
                    enabled: !view.countdown.running
                    onClicked: view.countdown.select(modelData * 60)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            NavButton {
                Layout.fillWidth: true
                glyph: view.countdown.running ? "pause" : "play"
                label: view.countdown.running ? I18n.tr("Pause")
                    : view.countdown.remainingSeconds > 0 && view.countdown.remainingSeconds < view.countdown.durationSeconds
                        ? I18n.tr("Resume") : I18n.tr("Start")
                accented: true
                onClicked: view.countdown.running ? view.countdown.pause() : view.countdown.start()
            }
            NavButton {
                Layout.fillWidth: true
                glyph: "reset"
                label: I18n.tr("Reset")
                onClicked: view.countdown.reset()
            }
        }
        Item { Layout.fillHeight: true }
    }
}
