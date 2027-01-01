pragma Singleton
import QtQuick

QtObject {
    // Empty selects the first connected output. Use a connector such as eDP-1.
    property string monitor: ""
    property bool enableMidStepHover: false
    property bool notchMode: false
    property bool reserveSpace: true
    // Legacy theme setting retained for compatibility; the layer uses a fixed collapsed inset.
    property bool reservePanelSpace: false
    property int windowGap: 12
    property bool followNoctaliaAccent: true
    property color accent: "#a6e2fa"
    property int hoverDelay: 90
    property int peekLeaveDelay: 200
    property int expandedLeaveDelay: 350
    // Grace for clicks displaced by a narrowing panel.
    property int panelEntryGrace: 3000
    property int panelLeaveDelay: 850
    property int osdTimeout: 1800
    // Notification cue fails closed unless lock/DND/filter safety is verified.
    property bool enableNotificationIsland: true
    property int notificationTimeout: 4500
}
