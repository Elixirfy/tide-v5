import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../config"

ColumnLayout {
    id: control
    required property string caption
    required property string glyph
    required property real level
    signal adjusted(real value)
    spacing: 5
    implicitHeight: 51
    RowLayout {
        Layout.fillWidth: true
        Text { text: control.caption; color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize; Layout.fillWidth: true }
        Text { text: I18n.percentage(slider.value * 100); color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize }
    }
    Slider {
        id: slider
        Layout.fillWidth: true
        Layout.preferredHeight: 32
        from: 0; to: 1
        value: control.level
        stepSize: 0.01
        padding: 0
        focusPolicy: Qt.NoFocus
        Accessible.name: control.caption
        onMoved: control.adjusted(value)
        background: Rectangle {
            x: slider.leftPadding; y: slider.topPadding
            width: slider.availableWidth; height: slider.availableHeight
            radius: height / 2; color: Theme.track
            // A fixed leading icon is legible at 0% as well as 100%.
            Rectangle {
                width: parent.width * slider.visualPosition
                height: parent.height; radius: parent.radius; color: Theme.accent
                Behavior on width { NumberAnimation { duration: 100 } }
            }
            Glyph {
                x: 11; anchors.verticalCenter: parent.verticalCenter
                name: control.glyph; size: 17
                color: slider.visualPosition * parent.width > 32 ? Theme.accentInk : Theme.text
            }
        }
        handle: Item { width: 0; height: slider.height }
    }
}
