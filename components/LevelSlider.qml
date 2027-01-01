import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../config"

Rectangle {
    id: row
    required property string caption
    required property string glyph
    required property real level
    signal adjusted(real value)
    implicitHeight: 44
    color: Theme.card
    radius: Theme.radiusFor("controlCenter") - Theme.padding

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 11
        anchors.rightMargin: 11
        spacing: 12
        Glyph { name: row.glyph; size: 17; color: Theme.accent }
        Slider {
            id: slider
            Layout.fillWidth: true
            from: 0
            to: 1
            value: row.level
            stepSize: 0.01
            implicitHeight: 22
            focusPolicy: Qt.NoFocus
            Accessible.name: row.caption
            onMoved: row.adjusted(value)
            background: Rectangle {
                x: slider.leftPadding
                y: slider.height / 2 - height / 2
                width: slider.availableWidth
                height: 5
                radius: height / 2
                color: Theme.track
                Rectangle {
                    width: parent.width * slider.visualPosition
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * Math.max(0, slider.availableWidth - width)
                y: slider.height / 2 - height / 2
                width: slider.pressed ? 13 : 10
                height: width
                radius: width / 2
                color: Theme.text
                Behavior on width { NumberAnimation { duration: Theme.fast } }
            }
        }
        Text {
            Layout.preferredWidth: 36
            text: I18n.percentage(slider.value * 100)
            horizontalAlignment: Text.AlignRight
            color: Theme.muted
            font.family: Theme.bodyFont
            font.pixelSize: Theme.smallSize
        }
    }
}
