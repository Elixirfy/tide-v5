import QtQuick
import QtQuick.Layouts
import "../config"

RowLayout {
    id: dots
    property var colors: []
    property int diameter: 13
    property int limit: 5
    readonly property var usable: (colors || []).filter(value =>
        /^#[0-9a-f]{6}$/i.test(String(value)) || /^#[0-9a-f]{8}$/i.test(String(value)))
        .slice(0, limit)
    spacing: 4
    Repeater {
        model: dots.usable
        delegate: Rectangle {
            required property var modelData
            Layout.preferredWidth: dots.diameter
            Layout.preferredHeight: dots.diameter
            radius: dots.diameter / 2
            color: modelData
            border.width: 1
            border.color: Theme.stroke
        }
    }
}
