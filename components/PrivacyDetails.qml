import QtQuick
import QtQuick.Layouts
import "../config"

Column {
    id: details
    property var captures: []
    property bool revealIdentity: false
    spacing: Theme.privacyRowSpacing
    height: captures.length > 0 ? Theme.privacyDetailHeight(captures.length) - 8 : 0
    Repeater {
        model: details.captures.length
        RowLayout {
            id: row
            required property int index
            readonly property var modelData: details.captures[index] || ({ kind: "", apps: [], more: false })
            objectName: "privacy-detail-" + modelData.kind
            width: details.width
            height: Theme.privacyRowHeight
            spacing: 7
            readonly property string applications: !details.revealIdentity ? I18n.tr("Details hidden")
                : modelData.apps.length ? modelData.apps.join(", ") + (modelData.more ? " …" : "")
                : I18n.tr("Application unavailable")
            Accessible.role: Accessible.StaticText
            Accessible.name: I18n.privacyKind(modelData.kind) + " · " + applications
            Rectangle {
                Layout.preferredWidth: Theme.privacyDotSize
                Layout.preferredHeight: Theme.privacyDotSize
                radius: width / 2
                color: Theme.privacyColor(row.modelData.kind)
            }
            Glyph {
                name: row.modelData.kind === "mic" ? "mic" : row.modelData.kind === "camera" ? "camera" : "screenShare"
                size: 15
                color: Theme.privacyColor(row.modelData.kind)
            }
            Text {
                Layout.maximumWidth: details.width * .55
                Layout.minimumWidth: 0
                text: I18n.privacyKind(row.modelData.kind)
                font.family: Theme.bodyFont
                font.pixelSize: Theme.labelSize
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.text
            }
            Text {
                objectName: "privacy-app-" + row.modelData.kind
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: row.applications
                textFormat: Text.PlainText
                font.family: Theme.bodyFont
                font.pixelSize: Theme.smallSize
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignRight
                color: Theme.muted
            }
        }
    }
}
