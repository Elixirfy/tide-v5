pragma Singleton
import QtQuick
import Quickshell
import "../config"

Scope {
    id: state
    property string baseMode: "collapsed"
    property string pickerParent: "collapsed"
    property bool pointerInside: false
    property bool privacyHoverActive: false
    property bool pinned: false
    property bool suppressHover: false
    property bool handoffPending: false
    // A narrowing panel can move away from the click; allow entry grace.
    property bool panelEntryPending: false
    property string osdKind: "volume"
    property real osdValue: 0
    property bool osdMuted: false
    // Only the current gated preview; never keep a content queue.
    property string notificationApp: ""
    property string notificationTitle: ""
    property string notificationBody: ""
    property string notificationDesktopEntry: ""
    property string notificationIconFile: ""
    readonly property bool notificationActive: notificationTimer.running
    readonly property bool panelOpen: ["controlCenter", "calendar", "timer", "workspacePicker", "launcher", "power", "theme", "wallpaper"].includes(baseMode)
    // Keyboard-first pages stay open during browsing; Esc/back/focus loss still dismiss.
    readonly property bool keyboardPanel: baseMode === "launcher" || baseMode === "theme" || baseMode === "wallpaper"
    // Priority: explicit panel > OSD > notification (TTL keeps running).
    readonly property string mode: panelOpen ? baseMode
        : osdTimer.running ? "osd"
        : notificationTimer.running ? "notification" : baseMode
    readonly property bool hoveringAllowed: !suppressHover && !handoffPending

    function show(mode: string): bool {
        if (!["collapsed", "peek", "expanded", "controlCenter", "calendar", "timer",
               "workspacePicker", "launcher", "power", "theme", "wallpaper"].includes(mode))
            return false;
        if (baseMode !== mode && ["wallpaper", "theme"].includes(mode))
            pickerParent = ["launcher", "expanded"].includes(baseMode) ? baseMode : "collapsed";
        openTimer.stop();
        closeTimer.stop();
        osdTimer.stop();
        clearNotification();
        finishPanelEntry();
        // Pin persists across pages until collapse/peek.
        if (mode === "collapsed" || mode === "peek") pinned = false;
        baseMode = mode;
        suppressHover = mode === "collapsed" && pointerInside;
        if (panelOpen && !keyboardPanel) {
            panelEntryPending = true;
            entrySettle.restart();
        }
        return true;
    }

    function backFromPicker(): void {
        if (baseMode !== "wallpaper" && baseMode !== "theme") return;
        const target = pickerParent;
        show(target);
        if (target === "expanded" && !pointerInside) {
            // A shrinking Back destination gets the same bounded entry grace as a page.
            panelEntryPending = true;
            entrySettle.restart();
        }
    }

    function finishPanelEntry(): void {
        entrySettle.stop();
        entryGrace.stop();
        panelEntryPending = false;
    }

    function beginHandoff(): void {
        handoffPending = true;
        show("collapsed");
    }

    function finishHandoff(): void {
        openTimer.stop();
        handoffPending = false;
        // Suppress hover after handoff until the pointer exits.
        suppressHover = pointerInside;
    }

    function mouseChanged(inside: bool): void {
        pointerInside = inside;
        if (!inside) suppressHover = false;
        // Transient geometry changes are not pointer-dismiss events.
        if (osdTimer.running || notificationTimer.running || handoffPending) return;
        if (inside) {
            closeTimer.stop();
            // Only settled destination entry arms normal leave.
            if (panelEntryPending && !entrySettle.running) finishPanelEntry();
            if (hoveringAllowed && baseMode === "collapsed") openTimer.restart();
        } else {
            openTimer.stop();
            armClose();
        }
    }

    function armClose(): void {
        if (!pointerInside && !pinned && !osdTimer.running && !notificationTimer.running
            && !keyboardPanel && !panelEntryPending && baseMode !== "collapsed")
            closeTimer.restart();
    }

    function notePanelKeyboardActivity(mode: string): void {
        if (baseMode !== mode || !panelOpen || keyboardPanel || pinned || pointerInside) return;
        closeTimer.stop();
        panelEntryPending = true;
        if (!entrySettle.running) entryGrace.restart();
    }

    function noteWorkspaceKeyboardActivity(): void {
        notePanelKeyboardActivity("workspacePicker");
    }

    function toggle(mode: string, returnMode: string): void {
        show(baseMode === mode ? returnMode : mode);
    }

    function togglePinned(): void {
        if (baseMode === "collapsed" || baseMode === "peek") return;
        pinned = !pinned;
        if (pinned) closeTimer.stop();
        else armClose();
    }

    function shortDisplay(value: string, limit: int): string {
        const text = value.replace(/[\x00-\x1f\x7f-\x9f\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, " ")
            .replace(/\s+/g, " ").trim();
        const chars = Array.from(text);
        return chars.length <= limit ? text : chars.slice(0, limit - 1).join("").trim() + "…";
    }

    function clearNotification(): void {
        notificationTimer.stop();
        notificationApp = "";
        notificationTitle = "";
        notificationBody = "";
        notificationDesktopEntry = "";
        notificationIconFile = "";
    }

    function finishNotification(): void {
        clearNotification();
        if (osdTimer.running || handoffPending || panelOpen) return;
        // Expired banner must not reopen hover under a held pointer.
        if (baseMode === "collapsed" && pointerInside) suppressHover = true;
        else armClose();
    }

    function dismissNotification(): void {
        if (notificationTimer.running) finishNotification();
        else clearNotification();
    }

    function notify(app: string, title: string, body: string): bool {
        return notifyPreview(app, title, body, "");
    }

    function notifyPreview(app: string, title: string, body: string, desktopEntry: string): bool {
        return notifyRich(app, title, body, desktopEntry, "");
    }

    function notifyRich(app: string, title: string, body: string, desktopEntry: string, verifiedIcon: string): bool {
        if (!NotificationPreference.enabled || panelOpen || pinned || handoffPending
            || (pointerInside && baseMode !== "collapsed"))
            return false;
        notificationApp = shortDisplay(app, 48);
        notificationTitle = shortDisplay(title, 80);
        notificationBody = shortDisplay(body, 180);
        notificationDesktopEntry = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,119}$/.test(desktopEntry)
            && !desktopEntry.includes("..") ? desktopEntry : "";
        notificationIconFile = verifiedIcon.startsWith("/") && verifiedIcon.length <= 512
            && !/[\x00-\x1f\x7f:]/.test(verifiedIcon) && !verifiedIcon.includes("..") ? verifiedIcon : "";
        openTimer.stop();
        closeTimer.stop();
        notificationTimer.restart();
        return true;
    }

    function osd(kind: string, value: real, muted: bool): bool {
        if (!["volume", "brightness"].includes(kind) || !Number.isFinite(value))
            return false;
        osdKind = kind;
        osdValue = Math.max(0, Math.min(1, value));
        osdMuted = muted;
        // Don't cover active interaction or external-panel handoff with OSD.
        if (panelOpen || pinned || handoffPending || (pointerInside && baseMode !== "collapsed"))
            return false;
        openTimer.stop();
        closeTimer.stop();
        osdTimer.restart();
        return true;
    }

    // Wait for morph completion before arming destination entry.
    Timer {
        id: entrySettle
        interval: Theme.motion + 32
        onTriggered: {
            if (!state.panelEntryPending) return;
            if (state.pointerInside) state.finishPanelEntry();
            else entryGrace.restart();
        }
    }
    Timer {
        id: entryGrace
        interval: Math.max(0, Config.panelEntryGrace)
        onTriggered: {
            if (!state.panelEntryPending) return;
            // Unentered unpinned panel returns to normal leave after grace.
            state.finishPanelEntry();
            state.armClose();
        }
    }

    Timer {
        id: openTimer
        interval: Config.hoverDelay
        onTriggered: {
            if (state.pointerInside && state.baseMode === "collapsed" && state.hoveringAllowed
                && !osdTimer.running && !notificationTimer.running)
                state.show(Config.enableMidStepHover && !state.privacyHoverActive ? "peek" : "expanded");
        }
    }

    Timer {
        id: closeTimer
        interval: state.panelOpen ? Config.panelLeaveDelay
            : state.baseMode === "peek" ? Config.peekLeaveDelay : Config.expandedLeaveDelay
        onTriggered: {
            if (!state.pointerInside && !state.pinned && !osdTimer.running && !notificationTimer.running
                && !state.keyboardPanel && !state.panelEntryPending)
                state.show("collapsed");
        }
    }

    Timer {
        id: osdTimer
        interval: Config.osdTimeout
        onTriggered: {
            if (notificationTimer.running) return;
            if (state.pointerInside && state.baseMode === "collapsed" && state.hoveringAllowed)
                openTimer.restart();
            else state.armClose();
        }
    }

    Timer {
        id: notificationTimer
        // Clamp latest-arrival TTL; retain no notification queue/history.
        interval: Math.max(250, Math.min(10000, Config.notificationTimeout))
        onTriggered: state.finishNotification()
    }

    Connections {
        target: NotificationPreference
        function onEnabledChanged() {
            if (!NotificationPreference.enabled) state.dismissNotification();
        }
    }
}
