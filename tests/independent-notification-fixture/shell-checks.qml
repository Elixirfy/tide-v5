    Text { id: fixtureSystemFont; visible: false }
    property int checks: 0
    property int failures: 0
    property int step: 0
    function check(value, name): void {
        checks++;
        if (!value) { failures++; console.error("OWN_SHELL_FAIL: " + name); }
    }
    function labelFound(item, value): bool {
        if (!item) return false;
        if (item.text === value && item.visible) return true;
        for (const child of (item.children || [])) if (labelFound(child,value)) return true;
        return false;
    }
    Timer {
        interval: 650; repeat: true; running: true
        onTriggered: {
            const stat = JSON.parse(api.status());
            if (step === 0) {
                check(stat.independentNotifications && stat.notificationsAvailable && stat.notificationReceiverPid > 0, "explicit mode and exact receiver PID visible");
                check(!notificationService.enabled, "native preview worker disabled");
                check(Theme.displayFont === fixtureSystemFont.font.family && Theme.bodyFont === fixtureSystemFont.font.family, "theme follows system text font");
                check(IslandState.notificationTitle === "Synthetic Sender" && stat.notificationActive, "receiver stdio preview reaches state");
                check(stat.pill.width > 248 && stat.pill.width <= 560, "rich preview responsive width");
                check(!api.status().includes("Synthetic Sender"), "status contains no text");
                api.openPanel("notifications");
            } else if (step === 1) {
                check(stat.mode === "controlCenter" && !stat.handoffPending, "own history uses same Island control center");
                check(root.ownedNotifications.history.length === 1, "actual receiver history response");
                check(labelFound(islandShell,"Synthetic Sender"), "real history row shown");
                check(labelFound(islandShell,"Open"), "real action button shown");
                check(bridgeCalls.length === 0, "Noctalia history panel never opened");
                root.ownedNotifications.setDnd(true);
            } else if (step === 2) {
                check(root.ownedNotifications.dnd && !stat.notificationsSafe && root.ownedNotifications.history.length === 0, "own DND clears history and preview");
                check(!labelFound(islandShell,"Synthetic Sender"), "private text removed from visual tree");
                check(stat.notificationsAvailable && bridgeCalls.length === 0, "own DND retains receiver no native call");
                api.dismiss();
            } else {
                check(stat.mode === "collapsed" && !root.ownedNotifications.historyOpen && root.ownedNotifications.history.length === 0, "closing control center clears history");
                api.openPanel("notifications"); api.dismiss();
                check(!root.ownedNotifications.historyOpen && root.ownedNotifications.history.length === 0, "immediate open/close before page reveal also drops history");
                console.log("OWN_SHELL_RESULT checks=" + root.checks + " failures=" + root.failures);
                Qt.quit();
            }
            step++;
        }
    }
