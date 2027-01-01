import QtQuick
import QtQuick.Window
import Quickshell.Widgets
import "../config"
import "../state"

ClippingRectangle {
    id: shell
    required property date now
    required property var workspace
    required property var media
    required property var audio
    required property var brightness
    required property var countdown
    property var battery: null
    property var network: null
    property var control: null
    property var privacyCaptures: []
    property bool privacyDetailsUnlocked: false
    readonly property int privacyCount: privacyCaptures.length
    readonly property real privacyExtraWidth: privacyCount > 0
        ? privacyCount * Theme.privacyDotSize + (privacyCount - 1) * Theme.privacyDotInterval + 9 : 0
    property var ownedNotifications: null
    property bool independentNotifications: ownedNotifications !== null
    signal openPanel(string panel)

    readonly property string mode: IslandState.mode
    readonly property bool resting: mode === "collapsed" || mode === "peek"
    readonly property bool clockShown: resting || mode === "expanded" || mode === "controlCenter"
    readonly property bool windowActive: Window.active
    readonly property bool hover: capsuleHover.hovered
    // Delay new-page reveal to avoid overlapping text during morph.
    property string revealedMode: mode
    readonly property bool pagesShown: revealedMode === "calendar" || revealedMode === "timer"
    onModeChanged: {
        revealTimer.stop();
        revealedMode = "";
        if (resting || mode === "osd" || mode === "notification") revealedMode = mode;
        else {
            if (IslandState.panelOpen) shell.forceActiveFocus(Qt.OtherFocusReason);
            revealTimer.restart();
        }
    }
    Timer {
        id: revealTimer
        interval: 108
        onTriggered: shell.revealedMode = shell.mode
    }
    readonly property bool compactActivity: (media.available && media.playing) || countdown.running
    // Drive clock alignment by progress, not its animated width.
    property real clockDock: resting ? 0 : 1
    property real clockPanelTop: mode === "controlCenter" ? 15 : 20
    property real clockPanelLeft: mode === "controlCenter" ? Theme.padding + 38 : Theme.padding + 3
    property real clockCompactOffset: (compactActivity ? 8 : 0) - privacyExtraWidth / 2

    Binding { target: IslandState; property: "privacyHoverActive"; value: shell.privacyCount > 0 }

    TextMetrics {
        id: idleClockMeasure
        text: I18n.clock(shell.now)
        font.family: Theme.displayFont
        font.weight: Theme.idleClockWeight
        font.pixelSize: Theme.idleClockSize
        font.letterSpacing: Theme.idleClockLetterSpacing
    }

    function pageWidth(page: string): real {
        let target = page === "notification" ? notificationView.recommendedWidth : Theme.widthFor(page);
        if (privacyCount > 0 && (page === "collapsed" || page === "peek"))
            target = Math.max(target, Math.ceil(idleClockMeasure.advanceWidth) + (compactActivity ? 36 : 20))
                + privacyExtraWidth;
        return Math.min(Math.max(1, parent.width - 16), target);
    }

    function targetHeight(page: string): real {
        if (page === "expanded") return Theme.heightFor(page, media.available, brightness.available)
            + Theme.privacyDetailHeight(privacyCount);
        if (page === "launcher") return launcherView.recommendedHeight;
        if (page === "workspacePicker") return Math.min(Theme.heightFor(page, false, false),
            Math.max(166, 75 + workspace.desktops.length * 58));
        return Theme.heightFor(page, media.available, brightness.available);
    }

    function pageHeight(page: string): real {
        const full = Math.min(Math.max(1, parent.height - Theme.edgeGap), targetHeight(page));
        return Math.max(1, full - (page === "calendar" || page === "timer" ? Theme.navigationInset : 0));
    }

    width: pageWidth(mode)
    height: Math.min(Math.max(1, parent.height - Theme.edgeGap), targetHeight(mode))
    anchors.horizontalCenter: parent.horizontalCenter
    y: Theme.edgeGap
    radius: Theme.radiusFor(mode)
    topLeftRadius: Config.notchMode ? 0 : radius
    topRightRadius: Config.notchMode ? 0 : radius
    color: Theme.surface
    border.width: 1
    border.color: shell.hover ? Qt.tint(Theme.stroke, Qt.alpha(Theme.accent, 0.20)) : Theme.stroke
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    contentInsideBorder: false
    antialiasing: true
    focus: true

    Behavior on width { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on radius { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on clockDock { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on clockPanelTop { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on clockPanelLeft { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
    Behavior on clockCompactOffset { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }

    HoverHandler { id: capsuleHover }
    onHoverChanged: IslandState.mouseChanged(hover)
    onWindowActiveChanged: {
        if (!windowActive && IslandState.panelOpen && !IslandState.pinned && !hover)
            IslandState.show("collapsed");
    }
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: IslandState.panelOpen && shell.revealedMode !== shell.mode
        onActivated: IslandState.show("collapsed")
    }
    Keys.onEscapePressed: event => {
        IslandState.show("collapsed");
        event.accepted = true;
    }

    ExpandedView {
        // Render target-sized pages inside the moving clip.
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("expanded")
        height: shell.pageHeight("expanded")
        y: shown ? 0 : 7
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        shown: shell.revealedMode === "expanded" && shell.mode === "expanded"
        visible: shown || opacity > 0
        enabled: shown
        opacity: shown ? 1 : 0
        now: shell.now
        workspace: shell.workspace
        media: shell.media
        battery: shell.battery
        network: shell.network
        countdown: shell.countdown
        privacyCaptures: shell.privacyCaptures
        privacyDetailsUnlocked: shell.privacyDetailsUnlocked && shell.hover
        onCalendarRequested: IslandState.show("calendar")
        onControlRequested: IslandState.show("controlCenter")
        onWorkspaceRequested: IslandState.show("workspacePicker")
        onLauncherRequested: IslandState.show("launcher")
        onTimerRequested: IslandState.show("timer")
        onWallpaperRequested: IslandState.show("wallpaper")
        onThemeRequested: IslandState.show("theme")
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    ControlCenterView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("controlCenter")
        height: shell.pageHeight("controlCenter")
        y: enabled ? 0 : 7
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        visible: opacity > 0
        enabled: shell.revealedMode === "controlCenter" && shell.mode === "controlCenter"
        opacity: enabled ? 1 : 0
        audio: shell.audio
        brightness: shell.brightness
        media: shell.media
        pinned: IslandState.pinned
        battery: shell.battery
        network: shell.network
        control: shell.control
        ownedNotifications: shell.ownedNotifications
        independentNotifications: shell.independentNotifications
        onPinRequested: IslandState.togglePinned()
        onBackRequested: IslandState.show("expanded")
        onLauncherRequested: IslandState.show("launcher")
        onTimerRequested: IslandState.show("timer")
        onOpenPanel: panel => shell.openPanel(panel)
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    CalendarView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("calendar")
        height: shell.pageHeight("calendar")
        y: shown ? 0 : 7
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        visible: opacity > 0
        enabled: shown
        shown: shell.revealedMode === "calendar" && shell.mode === "calendar"
        opacity: shown ? 1 : 0
        now: shell.now
        onCloseRequested: IslandState.toggle("calendar", "expanded")
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    TimerView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("timer")
        height: shell.pageHeight("timer")
        y: enabled ? 0 : 7
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        visible: opacity > 0
        enabled: shell.revealedMode === "timer" && shell.mode === "timer"
        opacity: enabled ? 1 : 0
        countdown: shell.countdown
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    LauncherView {
        id: launcherView
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("launcher")
        height: shell.pageHeight("launcher")
        y: shown ? 0 : 7
        active: shell.mode === "launcher"
        shown: shell.revealedMode === "launcher" && active
        visible: shown || opacity > 0
        enabled: shown
        opacity: shown ? 1 : 0
        onBackRequested: IslandState.show("expanded")
        onLaunched: IslandState.show("collapsed")
        onThemeRequested: IslandState.show("theme")
        onPowerRequested: IslandState.show("power")
        onWallpaperRequested: IslandState.show("wallpaper")
        onOpenPanel: panel => shell.openPanel(panel)
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    WorkspacePickerView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("workspacePicker")
        height: shell.pageHeight("workspacePicker")
        y: shown ? 0 : 7
        shown: shell.revealedMode === "workspacePicker" && shell.mode === "workspacePicker"
        visible: shown || opacity > 0
        enabled: shown
        opacity: shown ? 1 : 0
        workspace: shell.workspace
        onBackRequested: IslandState.show("expanded")
        onWorkspaceSelected: IslandState.show("collapsed")
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    PowerView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("power")
        height: shell.pageHeight("power")
        y: shown ? 0 : 7
        shown: shell.revealedMode === "power" && shell.mode === "power"
        visible: shown || opacity > 0
        enabled: shown
        opacity: shown ? 1 : 0
        control: shell.control
        onBackRequested: IslandState.show("launcher")
        onCompleted: IslandState.show("collapsed")
        onOpenPanel: panel => shell.openPanel(panel)
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    ThemeView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("theme")
        height: shell.pageHeight("theme")
        y: shown ? 0 : 7
        shown: shell.revealedMode === "theme" && shell.mode === "theme"
        visible: shown || opacity > 0
        enabled: shown
        opacity: shown ? 1 : 0
        control: shell.control
        onBackRequested: IslandState.backFromPicker()
        onOpenPanel: panel => shell.openPanel(panel)
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    WallpaperView {
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("wallpaper")
        height: shell.pageHeight("wallpaper")
        y: shown ? 0 : 7
        shown: shell.revealedMode === "wallpaper" && shell.mode === "wallpaper"
        visible: shown || opacity > 0
        enabled: shown
        opacity: shown ? 1 : 0
        control: shell.control
        onBackRequested: IslandState.backFromPicker()
        onOpenPanel: panel => shell.openPanel(panel)
        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: navigation.top
        anchors.leftMargin: Theme.padding
        anchors.rightMargin: Theme.padding
        anchors.bottomMargin: 7
        height: 1
        color: Theme.stroke
        opacity: navigation.opacity * 0.55
    }

    IslandNavigation {
        id: navigation
        z: 3
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Theme.padding
        anchors.rightMargin: Theme.padding
        anchors.bottomMargin: 10
        height: Theme.navigationHeight
        currentPage: shell.mode
        countdown: shell.countdown
        enabled: shell.pagesShown
        visible: opacity > 0
        opacity: enabled ? 1 : 0
        onChoose: page => { if (page !== shell.mode) IslandState.show(page); }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    NotificationView {
        id: notificationView
        anchors.horizontalCenter: parent.horizontalCenter
        width: shell.pageWidth("notification")
        height: shell.pageHeight("notification")
        visible: enabled
        enabled: shell.revealedMode === "notification" && shell.mode === "notification"
        opacity: enabled ? 1 : 0
        appName: IslandState.notificationApp
        title: IslandState.notificationTitle
        body: IslandState.notificationBody
        desktopEntry: IslandState.notificationDesktopEntry
        verifiedIcon: IslandState.notificationIconFile
        onOpenRequested: {
            IslandState.dismissNotification();
            shell.openPanel("notifications");
        }
        onDismissRequested: IslandState.dismissNotification()
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    OsdView {
        anchors.fill: parent
        anchors.leftMargin: Theme.padding
        anchors.rightMargin: Theme.padding
        kind: IslandState.osdKind
        level: IslandState.osdValue
        muted: IslandState.osdMuted
        opacity: shell.mode === "osd" ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }

    // Activity cue, not a synthesized audio meter.
    Item {
        width: 15; height: 14
        x: shell.mode === "peek" ? 24 : 10
        anchors.verticalCenter: parent.verticalCenter
        visible: opacity > 0
        opacity: shell.resting && shell.compactActivity ? 1 : 0
        Glyph {
            anchors.centerIn: parent; name: "timer"; size: 13
            color: Theme.accent; visible: shell.countdown.running
        }
        Row {
            anchors.centerIn: parent; spacing: 2
            visible: !shell.countdown.running
            Rectangle { y: 5; width: 2; radius: 1; height: 6; color: Theme.accent }
            Rectangle { y: 2; width: 2; radius: 1; height: 9; color: Theme.accent }
            Rectangle { y: 4; width: 2; radius: 1; height: 7; color: Theme.accent }
            Rectangle { y: 6; width: 2; radius: 1; height: 5; color: Theme.accent }
        }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }

    Row {
        id: privacyDots
        objectName: "privacy-dots"
        x: shell.width - width - 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.privacyDotInterval
        width: shell.privacyCount > 0 ? implicitWidth : 0
        visible: shell.resting && shell.privacyCount > 0 && x >= clockLabel.x + clockLabel.width + 4
            && x >= 0 && x + width <= shell.width
        Repeater {
            model: shell.resting ? shell.privacyCount : 0
            Rectangle {
                required property int index
                readonly property string kind: shell.privacyCaptures[index]?.kind || ""
                objectName: "privacy-dot-" + kind
                width: Theme.privacyDotSize; height: width; radius: width / 2
                color: Theme.privacyColor(kind)
                Accessible.role: Accessible.Graphic
                Accessible.name: I18n.privacyKind(kind)
            }
        }
    }

    // This single clock stays mounted through every morph.
    Text {
        id: clockLabel
        objectName: "island-clock"
        z: 2
        text: I18n.clock(shell.now)
        x: ((shell.width - width) / 2 + shell.clockCompactOffset) * (1 - shell.clockDock)
            + shell.clockPanelLeft * shell.clockDock
        y: ((shell.height - height) / 2) * (1 - shell.clockDock)
            + shell.clockPanelTop * shell.clockDock
        color: clockHover.hovered && !shell.resting ? Theme.accent : Theme.text
        font.family: Theme.displayFont
        font.weight: Theme.idleClockWeight
        font.pixelSize: shell.resting ? Theme.idleClockSize : shell.mode === "controlCenter" ? 21 : 36
        font.letterSpacing: shell.resting ? Theme.idleClockLetterSpacing : -0.5
        opacity: shell.clockShown ? 1 : 0
        visible: opacity > 0
        enabled: shell.clockShown
        Accessible.role: Accessible.Button
        Accessible.name: shell.resting ? I18n.tr("Open Island") : shell.mode === "expanded" ? I18n.tr("Open calendar") : I18n.tr("Return to overview")
        Accessible.onPressAction: activate()

        function activate(): void {
            if (shell.resting) IslandState.show("expanded");
            else if (shell.mode === "expanded") IslandState.show("calendar");
            else IslandState.show("expanded");
        }

        HoverHandler { id: clockHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: !shell.resting; onTapped: clockLabel.activate() }
        Behavior on font.pixelSize { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }

    Item {
        anchors.fill: parent
        enabled: shell.resting
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: IslandState.show("expanded") }
    }
}
