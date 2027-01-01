import QtQuick
import QtQuick.Layouts
import "../config"

Item {
    id: row
    property var scheme: null
    property string title: ""
    property var colors: []
    property bool applied: false
    property bool configured: false
    property bool hovered: false
    implicitHeight: 36

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: row.hovered ? Qt.alpha(Theme.card, 0.65) : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        visible: !!row.scheme
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        spacing: 9
        visible: !!row.scheme
        Rectangle {
            Layout.preferredWidth: 8
            Layout.preferredHeight: 8
            radius: 4
            color: row.colors.length ? row.colors[0] : Theme.stroke
            border.width: 1
            border.color: Theme.stroke
        }
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: row.title
            opacity: 0
            textFormat: Text.PlainText
            color: row.applied || row.hovered ? Theme.text : Theme.muted
            font.family: Theme.bodyFont
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        Text {
            text: row.applied ? (row.configured ? I18n.tr("Applied") : I18n.tr("Active")) : I18n.tr("Default")
            visible: row.applied || row.configured
            color: Theme.accent
            font.family: Theme.bodyFont
            font.pixelSize: Theme.smallSize
        }
        PaletteDots {
            colors: row.colors
            diameter: 9
            spacing: 3
            limit: 5
        }
    }
}
