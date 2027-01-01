import QtQuick
import Quickshell
import "state"
import "config"

ShellRoot {
    id: harness
    property int checks: 0
    property int failures: 0
    property int stepIndex: -1
    property var steps: [
        { delay: 30, run: function() {
            check(IslandState.baseMode === "collapsed" && IslandState.mode === "collapsed", "starts collapsed");
            check(!IslandState.show("invalid") && IslandState.mode === "collapsed", "rejects invalid mode");
            check(IslandState.show("expanded"), "explicit expanded");
            check(IslandState.osd("volume", 0.64, false), "OSD eligible over unpinned unattended overview");
            check(IslandState.mode === "osd" && IslandState.baseMode === "expanded", "OSD preserves base mode");
            check(!IslandState.osd("invalid", 0.5, false), "invalid OSD rejected");
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "osd", "OSD remains for timeout");
            check(IslandState.osd("brightness", 1.4, false), "repeat OSD restarts timer");
            check(IslandState.osdKind === "brightness" && IslandState.osdValue === 1, "clamp and update repeated OSD");
        } },
        { delay: 130, run: function() {
            check(IslandState.mode === "osd", "repeated OSD extends visibility");
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "expanded", "OSD returns to base mode");
        } },
        { delay: 220, run: function() {
            check(IslandState.mode === "collapsed", "unattended overview still dismisses");
            IslandState.mouseChanged(true);
        } },
        { delay: 15, run: function() {
            IslandState.mouseChanged(false);
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "collapsed", "hover-out cancels pending expansion");
            IslandState.mouseChanged(true);
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "expanded", "settled hover expands");
            check(!IslandState.osd("volume", 0.25, false) && IslandState.mode === "expanded", "OSD does not obstruct active pointer interaction");
            IslandState.mouseChanged(false);
        } },
        { delay: 50, run: function() {
            IslandState.mouseChanged(true);
        } },
        { delay: 260, run: function() {
            check(IslandState.mode === "expanded", "quick reentry cancels dismiss timer");
            IslandState.mouseChanged(false);
        } },
        { delay: 260, run: function() {
            check(IslandState.mode === "collapsed", "leave debounce dismisses overview");
            check(IslandState.show("controlCenter") && IslandState.panelOpen, "control center explicit mode");
            check(!IslandState.osd("volume", -0.5, true), "panel has priority over OSD");
            check(IslandState.mode === "controlCenter" && IslandState.osdValue === 0 && IslandState.osdMuted,
                "panel stays visible and latest volume metadata retained");
            IslandState.togglePinned();
            check(IslandState.pinned, "open page may be pinned");
            IslandState.show("calendar");
            check(IslandState.pinned && IslandState.mode === "calendar", "pin persists through page navigation");
            IslandState.mouseChanged(true);
            IslandState.mouseChanged(false);
        } },
        { delay: Theme.motion + 120, run: function() {
            check(IslandState.mode === "calendar", "pinned page does not auto-dismiss");
            check(IslandState.panelEntryPending, "panel remains protected during displaced-entry grace");
            IslandState.mouseChanged(true);
            check(!IslandState.panelEntryPending, "entering settled destination arms ordinary leave");
            IslandState.mouseChanged(false);
            IslandState.togglePinned();
        } },
        { delay: 330, run: function() {
            check(IslandState.mode === "collapsed" && !IslandState.pinned, "unpin outside closes after delay");
            IslandState.togglePinned();
            check(!IslandState.pinned, "collapsed mode cannot be pinned");
            IslandState.show("expanded");
            IslandState.mouseChanged(true);
            IslandState.beginHandoff();
            check(IslandState.mode === "collapsed" && IslandState.handoffPending, "external handoff collapses immediately");
            check(!IslandState.osd("volume", 0.9, false), "handoff protected from OSD");
            IslandState.mouseChanged(false);
            IslandState.mouseChanged(true);
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "collapsed", "handoff suppresses hover reentry");
            IslandState.finishHandoff();
            check(!IslandState.handoffPending && IslandState.suppressHover, "completed handoff suppresses held hover");
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "collapsed", "no auto reopen behind external panel");
            IslandState.mouseChanged(false);
            IslandState.mouseChanged(true);
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "expanded", "new entry after handoff opens normally");
            IslandState.show("collapsed");
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "collapsed", "explicit dismissal under pointer remains closed");
            IslandState.mouseChanged(false);
            Config.enableMidStepHover = true;
            IslandState.mouseChanged(true);
        } },
        { delay: 145, run: function() {
            check(IslandState.mode === "peek", "optional hover mid-step works");
            IslandState.show("expanded");
            IslandState.toggle("timer", "expanded");
            check(IslandState.mode === "timer" && IslandState.panelOpen, "toggle timer from expanded");
            IslandState.toggle("timer", "expanded");
            check(IslandState.mode === "expanded", "toggle timer back to expanded");
            IslandState.togglePinned();
            IslandState.show("collapsed");
            check(!IslandState.pinned, "explicit collapse clears pin");
            Config.enableMidStepHover = false;
            IslandState.show("workspacePicker");
            check(IslandState.mode === "workspacePicker" && IslandState.panelOpen,
                "workspace picker is a protected interactive panel");
            IslandState.toggle("launcher", "expanded");
            check(IslandState.mode === "launcher" && IslandState.panelOpen && IslandState.keyboardPanel,
                "launcher is a keyboard interactive panel");
            check(!IslandState.osd("volume", 0.5, false), "launcher protected from audio OSD");
            IslandState.mouseChanged(false);
        } },
        { delay: 330, run: function() {
            check(IslandState.mode === "launcher", "keyboard launcher stays open when pointer leaves");
            IslandState.toggle("launcher", "expanded");
            check(IslandState.mode === "expanded" && !IslandState.keyboardPanel,
                "launcher toggle returns to horizontal overview");
            // Simulate clicking the far-right status control of the wide
            // overview. The narrower control center drops the pointer during
            // its morph, which previously started an early leave timeout.
            IslandState.mouseChanged(true);
            IslandState.show("controlCenter");
            IslandState.mouseChanged(false);
            check(IslandState.panelEntryPending, "explicit narrowed panel starts destination-entry grace");
        } },
        { delay: Theme.motion + 100, run: function() {
            check(IslandState.mode === "controlCenter" && IslandState.panelEntryPending,
                "narrowed panel survives beyond ordinary leave delay during grace");
            IslandState.mouseChanged(true);
            check(!IslandState.panelEntryPending, "settled destination entry clears grace");
            IslandState.mouseChanged(false);
        } },
        { delay: 330, run: function() {
            check(IslandState.mode === "collapsed", "entered panel follows ordinary leave debounce");
            IslandState.show("workspacePicker");
            check(IslandState.panelEntryPending, "workspace picker also receives explicit-entry grace");
        } },
        { delay: Theme.motion + 32 + 240 + 70, run: function() {
            check(!IslandState.panelEntryPending && IslandState.mode === "workspacePicker",
                "unentered unpinned panel eventually resumes leave timing");
        } },
        { delay: 330, run: function() {
            check(IslandState.mode === "collapsed", "workspace picker never sticks forever without entry");
            IslandState.show("workspacePicker");
        } },
        { delay: Theme.motion + 32 + 180, run: function() {
            check(IslandState.mode === "workspacePicker", "workspace keyboard session starts before idle timeout");
            IslandState.noteWorkspaceKeyboardActivity();
        } },
        { delay: 330, run: function() {
            check(IslandState.mode === "workspacePicker", "workspace keyboard activity extends grace beyond original timeout");
            IslandState.noteWorkspaceKeyboardActivity();
        } },
        { delay: 540, run: function() {
            check(IslandState.mode === "collapsed", "workspace keyboard inactivity still auto-collapses");
            IslandState.show("launcher");
            IslandState.show("collapsed");
            check(IslandState.mode === "collapsed", "keyboard launcher can be explicitly dismissed");
            IslandState.show("power");
            check(IslandState.mode === "power" && IslandState.panelOpen
                && !IslandState.osd("volume", 0.4, false), "power page is protected state only");
            IslandState.show("expanded");
            IslandState.show("theme");
            check(IslandState.mode === "theme" && IslandState.panelOpen && IslandState.keyboardPanel,
                "theme browser is a protected keyboard panel");
            check(!IslandState.notify("Test App", "", "") && !IslandState.osd("volume", 0.5, false),
                "theme browser is not obscured by passive banners or device OSD");
            check(!IslandState.panelEntryPending, "keyboard theme browser does not start pointer-entry grace");
            IslandState.mouseChanged(true);
            IslandState.mouseChanged(false);
        } },
        { delay: Theme.motion + 32 + Config.panelEntryGrace + Config.panelLeaveDelay + 150, run: function() {
            check(IslandState.mode === "theme" && IslandState.keyboardPanel,
                "theme browser remains open past ordinary entry/leave delay while keyboard browsing");
            IslandState.backFromPicker();
            check(IslandState.mode === "expanded" && !IslandState.keyboardPanel,
                "explicit back from theme browser restores ordinary overview behavior");
            IslandState.show("wallpaper");
            check(IslandState.mode === "wallpaper" && IslandState.panelOpen && IslandState.keyboardPanel,
                "wallpaper picker is a protected keyboard panel");
            check(!IslandState.notify("Test App", "", "") && !IslandState.osd("brightness", 0.5, false),
                "wallpaper browsing is not obscured by passive banners or OSD");
            check(!IslandState.panelEntryPending, "keyboard wallpaper picker does not start pointer-entry grace");
            IslandState.mouseChanged(true);
            IslandState.mouseChanged(false);
        } },
        { delay: Theme.motion + 32 + Config.panelEntryGrace + Config.panelLeaveDelay + 150, run: function() {
            check(IslandState.mode === "wallpaper" && IslandState.keyboardPanel,
                "wallpaper picker stays open beyond leave while using keyboard or scroll");
            IslandState.show("collapsed");
            check(!IslandState.keyboardPanel, "explicit wallpaper dismissal restores ordinary state");
            check(!IslandState.panelEntryPending, "deliberate dismissal cancels stale entry grace");
            IslandState.show("launcher");
            IslandState.show("wallpaper");
            IslandState.backFromPicker();
            check(IslandState.mode === "launcher", "launcher-origin picker returns to launcher");
            IslandState.show("collapsed");
            IslandState.mouseChanged(false);
            IslandState.show("theme");
            IslandState.backFromPicker();
            check(IslandState.mode === "collapsed", "direct theme shortcut Back closes to desktop");
            IslandState.show("wallpaper");
            IslandState.backFromPicker();
            check(IslandState.mode === "collapsed", "direct wallpaper shortcut Back closes to desktop");
            IslandState.show("expanded");
            IslandState.show("wallpaper");
            IslandState.backFromPicker();
            check(IslandState.mode === "expanded" && IslandState.panelEntryPending,
                "overview-origin Back preserves destination with bounded entry grace");
            IslandState.show("collapsed");
            check(!IslandState.show("notification"), "notification is not a base IPC mode");
            IslandState.mouseChanged(false);
            check(IslandState.notify("  Test\tApp\u202e ", "", ""),
                "idle arrival accepted by transient notification state");
            check(IslandState.mode === "notification" && IslandState.baseMode === "collapsed"
                && IslandState.notificationActive, "notification morph preserves collapsed base");
            check(IslandState.notificationApp === "Test App", "generic app label sanitized");
        } },
        { delay: 250, run: function() {
            check(IslandState.mode === "notification", "notification remains through initial TTL");
            IslandState.notifyRich("Next Test App", "Minh", "Hẹn gặp lúc 12:30 ✨", "org.example.Chat", "");
            check(IslandState.notificationApp === "Next Test App" && IslandState.notificationTitle === "Minh"
                && IslandState.notificationBody === "Hẹn gặp lúc 12:30 ✨" && IslandState.notificationDesktopEntry === "org.example.Chat",
                "latest arrival replaces ephemeral preview");
        } },
        { delay: 180, run: function() {
            IslandState.osd("volume", 0.7, false);
            check(IslandState.mode === "osd" && IslandState.notificationActive,
                "immediate device OSD outranks pending notification");
        } },
        { delay: 260, run: function() {
            check(IslandState.mode === "notification" && IslandState.notificationActive,
                "notification returns after OSD within latest arrival TTL");
        } },
        { delay: 220, run: function() {
            check(IslandState.mode === "collapsed" && !IslandState.notificationActive
                && !IslandState.notificationApp && !IslandState.notificationTitle
                && !IslandState.notificationBody && !IslandState.notificationDesktopEntry && !IslandState.notificationIconFile,
                "notification expires, restores base and clears ephemeral content");
            IslandState.show("expanded");
            IslandState.mouseChanged(true);
            check(!IslandState.notify("Test App", "", "") && IslandState.mode === "expanded",
                "notification does not cover active hover overview");
            IslandState.mouseChanged(false);
            IslandState.togglePinned();
            check(!IslandState.notify("Test App", "", ""), "pinned overview blocks notification");
            IslandState.show("controlCenter");
            check(!IslandState.notify("Test App", "", "") && IslandState.mode === "controlCenter",
                "intentional panel blocks incoming notification");
            check(!IslandState.notificationActive && !IslandState.notificationApp,
                "suppressed arrival retains no banner content");
            IslandState.show("collapsed");
            IslandState.beginHandoff();
            check(!IslandState.notify("Test App", "", ""), "external handoff suppresses notification");
            IslandState.finishHandoff();
            IslandState.show("expanded");
            check(IslandState.notify("Test App", "", ""), "unattended overview accepts notification");
            IslandState.dismissNotification();
            check(IslandState.mode === "expanded" && !IslandState.notificationApp,
                "banner dismiss restores prior overview and clears data");
        } },
        { delay: 280, run: function() {
            check(IslandState.mode === "collapsed", "restored unattended overview auto-dismisses normally");
            IslandState.mouseChanged(true);
            check(IslandState.notify("Test App", "", ""), "idle collapsed pill can morph under pointer");
        } },
        { delay: 620, run: function() {
            check(IslandState.mode === "collapsed" && IslandState.suppressHover,
                "expired passive banner does not auto-open under held pointer");
            IslandState.mouseChanged(false);
            IslandState.notifyRich("Test App", "Fixture summary", "Fixture body", "org.example.Chat", "");
            IslandState.show("controlCenter");
            check(IslandState.mode === "controlCenter" && !IslandState.notificationActive
                && !IslandState.notificationApp && !IslandState.notificationTitle && !IslandState.notificationBody,
                "explicit user panel cancels notification");
            IslandState.show("collapsed");
            IslandState.notify("Test App", "Fixture summary", "Fixture body");
            Config.enableNotificationIsland = false;
            check(!IslandState.notificationActive && !IslandState.notificationTitle && !IslandState.notificationBody
                && !IslandState.notify("Test App", "", ""),
                "disabling notifications clears and rejects banners");
            Config.enableNotificationIsland = true;
            finish();
        } }
    ]

    function check(condition, label) {
        checks++;
        if (!condition) {
            failures++;
            console.error("STATE_FAIL: " + label + " [base=" + IslandState.baseMode +
                " mode=" + IslandState.mode + " pointer=" + IslandState.pointerInside + "]");
        } else console.log("STATE_PASS: " + label);
    }

    function finish() {
        console.log("STATE_TEST_RESULT checks=" + checks + " failures=" + failures);
        Qt.quit();
    }

    function next() {
        stepIndex++;
        if (stepIndex >= steps.length) return;
        const step = steps[stepIndex];
        driver.interval = step.delay;
        driver.restart();
    }

    Timer {
        id: driver
        onTriggered: {
            harness.steps[harness.stepIndex].run();
            harness.next();
        }
    }

    Component.onCompleted: {
        Config.hoverDelay = 60;
        Config.expandedLeaveDelay = 200;
        Config.panelLeaveDelay = 240;
        Config.panelEntryGrace = 240;
        Config.osdTimeout = 220;
        Config.notificationTimeout = 520;
        next();
    }
}
