// PREVIEW ONLY. Qt software backend has no ShaderEffect support. Preserve the
// public geometry and content-parent semantics of Quickshell's ClippingRectangle;
// draw the native Rectangle and use rectangular clipping in place of rounded shader clipping.
import QtQuick
Item {
    id: root
    property bool contentUnderBorder: false
    property bool contentInsideBorder: !contentUnderBorder
    property alias color: rectangle.color
    property alias antialiasing: rectangle.antialiasing
    property alias border: rectangle.border
    property alias radius: rectangle.radius
    property alias topLeftRadius: rectangle.topLeftRadius
    property alias topRightRadius: rectangle.topRightRadius
    property alias bottomLeftRadius: rectangle.bottomLeftRadius
    property alias bottomRightRadius: rectangle.bottomRightRadius
    default property alias data: contentItem.data
    property alias children: contentItem.children
    readonly property alias contentItem: contentItem
    Rectangle {
        id: rectangle
        anchors.fill: root
        color: "white"
    }
    Item {
        anchors.fill: root
        clip: true
        Item {
            id: contentItem
            anchors.fill: parent
            anchors.margins: root.contentInsideBorder ? root.border.width : 0
        }
    }
}
