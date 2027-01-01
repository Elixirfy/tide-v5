import QtQuick
import QtQuick.Layouts
import "../config"

Rectangle {
    id: hero
    required property string title
    required property var colors
    required property color surface
    required property color textColor
    required property color mutedColor
    required property color accent
    required property string statusText
    required property string artwork
    required property bool applied
    required property bool compact
    required property real emphasis
    radius: 14
    color: surface
    border.width: 1
    border.color: Qt.alpha(accent, applied ? .28 : .6)
    opacity: Math.min(1, Math.max(0, (emphasis - .12) / .40))
    clip: true
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }

    Item {
        anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.margins: 7
        width: parent.width * (hero.compact ? .36 : .43) - 7
        opacity: Math.min(1, Math.max(0, (hero.emphasis - .38) / .40))
        Image {
            id: wallpaperArt
            anchors.fill: parent
            source: hero.artwork
            sourceSize: Qt.size(360, 190)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            opacity: status === Image.Ready ? .78 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        }
        Rectangle {
            anchors.fill: parent
            visible: wallpaperArt.status !== Image.Ready
            radius: 9
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: hero.surface }
                GradientStop { position: 1; color: hero.colors.length ? Theme.mix(hero.surface, hero.accent, .27) : hero.surface }
            }
        }
        Item {
            anchors.centerIn: parent
            width: Math.min(130, parent.width - 20)
            height: Math.max(1, Math.min(60, parent.height - 8))
            visible: wallpaperArt.status !== Image.Ready && hero.colors.length > 0
            Rectangle {
                x: parent.width * .16; y: 5
                width: parent.width * .84; height: parent.height * .80
                radius: 11
                color: hero.surface
                border.width: 1; border.color: Qt.alpha(hero.accent, .38)
            }
            Rectangle {
                x: 2; y: parent.height * .18
                width: parent.width * .70; height: parent.height * .80
                radius: 11
                color: Theme.mix(hero.surface, hero.accent, .17)
                border.width: 1; border.color: Qt.alpha(hero.accent, .55)
                Row {
                    anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 8
                    spacing: 4
                    Repeater {
                        model: Math.min(3, hero.colors.length)
                        delegate: Rectangle {
                            required property int index
                            width: 6; height: 6; radius: 3
                            color: hero.colors[index]
                        }
                    }
                }
                Rectangle {
                    anchors.left: parent.left; anchors.bottom: parent.bottom
                    anchors.margins: 8
                    width: parent.width * .53; height: 5; radius: 3
                    color: hero.accent
                }
            }
            Rectangle {
                x: parent.width * .70; y: 0
                width: parent.width * .24; height: parent.height * .36
                radius: 8
                color: hero.colors[2] || hero.accent
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: wallpaperArt.status === Image.Ready
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: hero.surface }
                GradientStop { position: .6; color: Qt.alpha(hero.surface, .18) }
                GradientStop { position: 1; color: Qt.alpha(hero.surface, 0) }
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 13
        anchors.rightMargin: parent.width * (hero.compact ? .36 : .43)
        spacing: 5
        opacity: Math.min(1, Math.max(0, (hero.emphasis - .38) / .40))
        Text {
            Layout.fillWidth: true; Layout.minimumWidth: 0
            text: hero.title
            opacity: 0
            textFormat: Text.PlainText
            color: hero.textColor; font.family: Theme.displayFont
            font.pixelSize: hero.compact ? 15 : 18; font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        PaletteDots {
            colors: hero.colors
            diameter: hero.compact ? 12 : 15
            spacing: 5
            limit: 5
            visible: usable.length > 0
        }
        Text {
            Layout.fillWidth: true
            visible: hero.colors.length === 0
            text: I18n.tr("No preview colors")
            color: hero.mutedColor; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
            elide: Text.ElideRight
        }
        Text {
            Layout.fillWidth: true; Layout.minimumWidth: 0
            text: hero.statusText
            color: hero.mutedColor; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
            textFormat: Text.PlainText; elide: Text.ElideRight
        }
    }
}
