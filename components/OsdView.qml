import QtQuick
import QtQuick.Layouts
import "../config"

RowLayout {
    id: osd
    required property string kind
    required property real level
    required property bool muted
    spacing: 10
    Glyph {
        name: osd.kind === "brightness" ? "sun" : osd.muted ? "muted" : "volume"
        size: 18
        color: Theme.accent
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 7
        radius: height / 2
        color: Theme.track
        Rectangle {
            width: parent.width * (osd.muted ? 0 : osd.level)
            height: parent.height
            radius: parent.radius
            color: Theme.accent
            Behavior on width { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        }
    }
    Text {
        Layout.preferredWidth: 36
        horizontalAlignment: Text.AlignRight
        color: Theme.text
        font.family: Theme.bodyFont
        font.pixelSize: 12
        text: osd.muted ? I18n.tr("Mute") : I18n.percentage(osd.level * 100)
    }
}
