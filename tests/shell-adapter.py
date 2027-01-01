#!/usr/bin/env python3
"""Generate a native QML adapter from a copied production root.

Only the unavailable compositor window is substituted. Test real root IPC
function bodies, IslandShell, state, theme and actual NoctaliaBridge against
a harmless process fixture.
No assertion here proves Wayland input delivery or app workarea behavior.
"""
import os, pathlib, re, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text()
def replace_once(old, new):
    global s
    assert s.count(old) == 1, old
    s = s.replace(old, new, 1)

replace_once("    PanelWindow {", "    FloatingWindow {")
replace_once("        anchors { top: true; left: true; right: true }", "        implicitWidth: Number(Quickshell.env(\"ISLAND_TEST_ADAPTER_WIDTH\") || 1280)")
replace_once("        exclusionMode: Config.reserveSpace ? ExclusionMode.Normal : ExclusionMode.Ignore\n", "")
replace_once("        exclusiveZone: reservedZone\n", "")
s, n = re.subn(r"^        WlrLayershell\.[^\n]*\n", "", s, flags=re.M)
assert n == 3, "Expected the three compositor-specific WlrLayershell assignments"
replace_once("""    NoctaliaBridge {
        id: noctalia
        outputName: panel.output?.name || ""
        statusVisible: IslandState.baseMode === "controlCenter" || IslandState.baseMode === "theme"
        schemeVisible: IslandState.baseMode === "theme"
        wallpaperVisible: IslandState.baseMode === "wallpaper"
    }""", """    NoctaliaBridge {
        id: noctalia
        outputName: panel.output?.name || ""
        statusVisible: IslandState.baseMode === "controlCenter" || IslandState.baseMode === "theme"
        schemeVisible: IslandState.baseMode === "theme"
        wallpaperVisible: IslandState.baseMode === "wallpaper"
        onOpened: target => root.bridgeCalls = root.bridgeCalls.concat([target])
    }""")
replace_once('    IpcHandler {\n        target: "island"', '    IpcHandler {\n        id: api\n        target: "island"')

suffix = '''
    property int checkCount: 0
    property int failCount: 0
    property int compactZone: -1
    property int surfaceW: -1
    property int surfaceH: -1
    property int index: -1
    property int samples: 0
    property int unstableSamples: 0
    property int badMaskSamples: 0
    property var bridgeCalls: []

    function result(): var { return JSON.parse(api.status()); }

    function visibleType(item, name): bool {
        if (!item) return false;
        if (String(item).includes(name) && item.visible && item.enabled && item.opacity > 0.5)
            return true;
        for (const child of (item.children || [])) if (visibleType(child, name)) return true;
        return false;
    }

    function check(value, label) {
        checkCount++;
        if (!value) {
            failCount++;
            console.error("SHELL_FAIL: " + label + " status=" + api.status());
        } else console.log("SHELL_PASS: " + label);
    }

    function stable(label) {
        const value = result();
        check(value.reservedTop === compactZone, "fixed compact reservation - " + label);
        check(value.surface.width === surfaceW && value.surface.height === surfaceH,
            "stable surface size - " + label);
        check(Math.abs(value.pill.x - (surfaceW - value.pill.width) / 2) < 2,
            "pill stays centered - " + label);
        check(value.pill.y >= 0 && value.pill.y + value.pill.height <= surfaceH + 1,
            "pill fits fixed surface - " + label);
    }

    function compactInset() {
        const value = result();
        check(value.pill.y === 7 && value.pill.height === 33 && value.reservedTop === 42
            && value.reservedTop - (value.pill.y + value.pill.height) === 2,
            "default compact reserve leaves exactly 2px beyond collapsed pill");
        check(Theme.zoneFor("expanded", true, true, true) === value.reservedTop,
            "legacy reserve helper agrees with fixed root reserve");
        const gap = Config.windowGap;
        Config.windowGap = -4;
        check(result().reservedTop === value.pill.y + value.pill.height,
            "negative extra gap cannot reserve less than the collapsed pill");
        Config.windowGap = gap;
        Config.reserveSpace = false;
        check(result().reservedTop === 0, "reservation opt-out is still available");
        Config.reserveSpace = true;
        check(result().reservedTop === compactZone, "restored fixed default reserve");
    }

    function settled(label) {
        const value = result();
        check(value.mode === label, "actual root IPC mode " + label);
        check(Math.abs(value.pill.width - Math.min(surfaceW - 16, Theme.widthFor(label))) < 2,
            "pill settles to target width " + label);
        stable(label);
    }

    property var checks: [
        { delay: 550, run: function() {
            const value = result();
            compactZone = Theme.edgeGap + Theme.heightFor("collapsed", false, false) + Config.windowGap;
            surfaceW = value.surface.width;
            surfaceH = value.surface.height;
            check(api.ready(), "legacy ready() returns true after backing window visible");
            check(value.protocol === 1 && value.ready === true && Number.isInteger(value.outputs), "supervisor health protocol in status");
            check(value.mode === "collapsed", "startup mode");
            stable("collapsed");
            compactInset();
            check(!api.showMode("unknown") && result().mode === "collapsed", "invalid explicit mode rejected");
            check(!api.openPanel("bogus") && !result().handoffPending, "invalid external panel rejected");
            check(!noctalia.screenshotAvailable ? !api.openPanel("screenshot") : true,
                "unavailable screenshot intent rejected without starting UI");
            check(noctalia.available, "actual NoctaliaBridge discovers isolated process fixture");
            api.toggleExpanded();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("expanded");
            api.toggleControlCenter();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("controlCenter");
            check(!api.previewOsd("volume", 45, false) && result().mode === "controlCenter",
                "preview OSD cannot obscure active panel");
            api.togglePinned();
            api.toggleCalendar();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("calendar");
            check(result().pinned, "root pin persists between modes");
            api.toggleTimer();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("timer");
            api.toggleWorkspacePicker();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("workspacePicker");
            check(IslandState.panelOpen, "workspace picker asks for panel keyboard policy");
            api.toggleLauncher();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("launcher");
            check(IslandState.panelOpen && IslandState.keyboardPanel, "launcher has interactive keyboard mode");
            check(visibleType(islandShell, "LauncherView"), "native launcher component is rendered");
            api.togglePower();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("power");
            check(visibleType(islandShell, "PowerView"), "native power component rendered without invoking action");
            api.toggleThemePage();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("theme");
            check(visibleType(islandShell, "ThemeView"), "native theme component rendered without applying mode");
            api.toggleWallpaperPicker();
        } },
        { delay: Theme.motion + 150, run: function() {
            settled("wallpaper");
            check(visibleType(islandShell, "WallpaperView"), "native wallpaper component rendered without applying wallpaper");
            api.dismiss();
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("collapsed");
            check(!result().pinned, "root dismiss clears pin");
            check(!api.previewOsd("bad", 12, false) && !api.previewOsd("volume", -1, false)
                && !api.previewOsd("brightness", 101, false), "visual preview argument validation");
            check(api.previewOsd("brightness", 65, false), "valid visual preview accepted");
        } },
        { delay: Theme.motion + 120, run: function() {
            settled("osd");
            check(IslandState.osdKind === "brightness" && IslandState.osdValue === 0.65,
                "visual-only preview payload reaches real state");
            api.showMode("expanded");
            check(result().mode === "expanded", "explicit open interrupts OSD");
            api.openWallhaven();
            check(result().mode === "collapsed" && result().handoffPending,
                "Wallhaven callback enters collapsed handoff");
            // New explicit open should cancel old handoff before it can toggle.
            api.showMode("expanded");
            check(!result().handoffPending, "explicit reopen cancels stale handoff");
        } },
        { delay: Theme.motion + 120, run: function() {
            check(bridgeCalls.length === 0, "canceled handoff made no bridge call");
            api.openWallhaven();
        } },
        { delay: Theme.motion + 180, run: function() {
            check(!result().handoffPending && bridgeCalls.length === 1 &&
                bridgeCalls[0] === "wallhaven", "completed Wallhaven handoff calls bridge exactly once");
            stable("after Wallhaven");
            api.openWallpaper();
            api.dismiss();
        } },
        { delay: Theme.motion + 120, run: function() {
            check(bridgeCalls.length === 1 && !result().handoffPending,
                "explicit dismissal cancels queued wallpaper handoff");
            check(api.openPanel("calculator"), "new generic external intent accepted");
        } },
        { delay: Theme.motion + 180, run: function() {
            check(bridgeCalls.length === 2 && bridgeCalls[1] === "calculator",
                "calculator intent reaches real Noctalia bridge once");
            check(api.openPanel("settings"), "settings external intent accepted");
        } },
        { delay: Theme.motion + 180, run: function() {
            check(bridgeCalls.length === 3 && bridgeCalls[2] === "settings",
                "settings intent reaches real Noctalia bridge once");
            Config.reserveSpace = false;
            check(result().reservedTop === 0, "reserveSpace false disables workarea inset");
            Config.reserveSpace = true;
            stable("reservation restored");
            IslandState.show("collapsed");
            IslandState.mouseChanged(false);
            check(IslandState.notifyRich("Synthetic app", "SYNTHETIC_STATUS_TITLE", "SYNTHETIC_STATUS_BODY", "org.example.Chat", ""),
                "synthetic rich preview accepted for status privacy check");
        } },
        { delay: Theme.motion + 120, run: function() {
            const raw = api.status();
            check(!raw.includes("SYNTHETIC_STATUS_TITLE") && !raw.includes("SYNTHETIC_STATUS_BODY")
                && !raw.includes("Synthetic app") && !raw.includes("org.example.Chat"), "status never exposes preview content or app identity");
            check(result().mode === "notification" && result().notificationActive && result().pill.height === 78
                && result().pill.width >= 248 && result().pill.width <= Theme.widthFor("notification"),
                "notification width follows content while height stays fixed");
            stable("notification preview");
            api.dismiss();
            check(!IslandState.notificationActive && !IslandState.notificationTitle && !IslandState.notificationBody,
                "explicit collapse clears preview immediately");
            check(api.openPanel("notifications"), "notification history opens through explicit handoff");
        } },
        { delay: Theme.motion + 180, run: function() {
            check(bridgeCalls.length === 4 && bridgeCalls[3] === "notifications",
                "history handoff reaches native panel once");
            check(samples > 30 && unstableSamples === 0,
                "continuous morph sampled with stable reservation/surface/centering (" + samples + " samples)");
            check(samples > 30 && badMaskSamples === 0,
                "input mask bindings follow item and radii at every sampled frame");
            console.log("SHELL_TEST_RESULT checks=" + checkCount + " failures=" + failCount +
                " reservedTop=" + compactZone + " surface=" + surfaceW + "x" + surfaceH +
                " sampledFrames=" + samples);
            Qt.quit();
        } }
    ]

    function next() {
        index++;
        if (index >= checks.length) return;
        driver.interval = checks[index].delay;
        driver.restart();
    }

    Timer {
        interval: 16
        repeat: true
        running: root.compactZone >= 0
        onTriggered: {
            root.samples++;
            const value = root.result();
            if (value.reservedTop !== root.compactZone || value.surface.width !== root.surfaceW
                || value.surface.height !== root.surfaceH
                || Math.abs(value.pill.x - (root.surfaceW - value.pill.width) / 2) > 2
                || value.pill.y < 0 || value.pill.y + value.pill.height > root.surfaceH + 1)
                root.unstableSamples++;
            // This verifies the real Region bindings, not actual native event
            // delivery (the cloud offscreen platform doesn't apply Qt masks).
            if (panel.mask.item !== islandShell || Math.abs(panel.mask.radius - islandShell.radius) > 1
                || Math.abs(panel.mask.topLeftRadius - islandShell.topLeftRadius) > 1
                || Math.abs(panel.mask.topRightRadius - islandShell.topRightRadius) > 1)
                root.badMaskSamples++;
        }
    }

    Timer {
        id: driver
        onTriggered: {
            root.checks[root.index].run();
            root.next();
        }
    }

    Component.onCompleted: next()
'''
if os.environ.get("ISLAND_TEST_NOTIFICATION_ONLY") == "1":
    start = suffix.index("    property var checks: [")
    end = suffix.index("\n    function next()", start)
    suffix = suffix[:start] + '''
    property int idleTextSize: 0
    property string idleTextFamily: ""
    property int idleTextWeight: 0
    property real idleTextLetterSpacing: 0
    TextMetrics { id: expectedTitle }
    TextMetrics { id: expectedBody }

    function namedItem(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found = namedItem(child, name);
            if (found) return found;
        }
        return null;
    }

    function visibleText(item, text) {
        if (!item || !item.visible || item.opacity < 0.01) return null;
        if (item.text === text) return item;
        for (const child of item.children || []) {
            const found = visibleText(child, text);
            if (found) return found;
        }
        return null;
    }

    function fontPreview(label, titleVisible, bodyVisible, truncated) {
        const title = namedItem(islandShell, "notification-title");
        const body = namedItem(islandShell, "notification-body");
        check(!!title && !!body, "actual notification text labels - " + label);
        if (!title || !body) return;
        check(idleTextSize === 15 && title.font.pixelSize === idleTextSize && body.font.pixelSize === idleTextSize,
            "title and body equal measured idle clock font size - " + label);
        check(title.font.family === idleTextFamily && body.font.family === idleTextFamily,
            "notification retains idle system font family - " + label);
        check(idleTextWeight === Font.DemiBold && title.font.weight === idleTextWeight
            && body.font.weight === idleTextWeight, "title and body match actual idle DemiBold weight - " + label);
        check(Math.abs(idleTextLetterSpacing - 0.35) < 0.01
            && Math.abs(title.font.letterSpacing - idleTextLetterSpacing) < 0.01
            && Math.abs(body.font.letterSpacing - idleTextLetterSpacing) < 0.01,
            "title and body match actual idle letter spacing - " + label);
        check(title.visible === titleVisible && body.visible === bodyVisible,
            "only available summary/body visible - " + label);
        check(title.textFormat === Text.PlainText && body.textFormat === Text.PlainText &&
            title.elide === Text.ElideRight && body.elide === Text.ElideRight &&
            body.maximumLineCount === 2 && body.wrapMode === Text.Wrap,
            "plain text + intended elision and two-line cap - " + label);
        const bounds = item => {
            const pos = item.mapToItem(islandShell, 0, 0);
            return pos.x >= -1 && pos.y >= -1 && pos.x + item.width <= islandShell.width + 1
                && pos.y + item.height <= islandShell.height + 1 && item.contentHeight <= item.height + 1;
        };
        check((!titleVisible || bounds(title)) && (!bodyVisible || bounds(body)),
            "all visible notification text fits the actual pill - " + label);
        check(!titleVisible || title.lineCount === 1, "title one line - " + label);
        check(!bodyVisible || (body.lineCount >= 1 && body.lineCount <= 2), "body no more than two lines - " + label);
        if (titleVisible && bodyVisible) {
            const top = title.mapToItem(islandShell, 0, 0);
            const bottom = body.mapToItem(islandShell, 0, 0);
            check(bottom.y >= top.y + title.height - 1, "summary/body do not overlap - " + label);
        }
        if (truncated) check(title.truncated && body.truncated && body.lineCount === 2,
            "long summary and body really elide at the measured width");
        expectedTitle.font = title.font;
        expectedTitle.text = title.text;
        expectedBody.font = body.font;
        expectedBody.text = body.text;
        const target = Math.min(surfaceW - 16, Math.max(248, Math.min(560,
            Math.ceil(124 + Math.max(expectedTitle.advanceWidth, expectedBody.advanceWidth)))));
        check(Math.abs(islandShell.width - target) < 1, "width uses rendered fonts with minimum/maximum clamp - " + label);
        check(!visibleText(islandShell, "Synthetic app"), "app name never displayed - " + label);
        console.log("NOTIFICATION_FONT", label, "idle", idleTextSize, "title", title.font.pixelSize,
            "body", body.font.pixelSize, "family", idleTextFamily,
            "weights", idleTextWeight, title.font.weight, body.font.weight,
            "spacing", idleTextLetterSpacing, title.font.letterSpacing, body.font.letterSpacing, "locale", I18n.language,
            "pill", islandShell.width, islandShell.height, "lineCounts", title.lineCount, body.lineCount);
    }

    property var checks: [
        { delay: 650, run: function() {
            const value = result();
            compactZone = Theme.edgeGap + Theme.heightFor("collapsed", false, false) + Config.windowGap;
            surfaceW = value.surface.width;
            surfaceH = value.surface.height;
            check(api.ready() && value.protocol===1 && value.ready, "root health protocol");
            check(value.notificationsEnabled===true, "missing preference uses enabled Config default");
            stable("collapsed");
            compactInset();
            check(value.mode==="collapsed" && !api.showMode("notification"), "transient notification not an IPC base mode");
            const idle = namedItem(islandShell, "island-clock") || visibleText(islandShell, I18n.clock(islandShell.now));
            idleTextSize = idle ? idle.font.pixelSize : 0;
            idleTextFamily = idle ? idle.font.family : "";
            idleTextWeight = idle ? idle.font.weight : 0;
            idleTextLetterSpacing = idle ? idle.font.letterSpacing : 0;
            check(!!idle && idle.visible && idleTextSize === 15 && idleTextWeight === Font.DemiBold
                && Math.abs(idleTextLetterSpacing - 0.35) < 0.01, "actual idle clock has 15 logical px DemiBold and 0.35px spacing");
            IslandState.mouseChanged(false);
            check(IslandState.notifyRich("Synthetic app", "SYN_T", "Ok", "org.example.Chat", ""),
                "synthetic short notification accepted");
        } },
        { delay: Theme.motion + 120, run: function() {
            const value = result();
            check(value.mode==="notification" && value.notificationActive && value.pill.width===248 && value.pill.height===78,
                "short content uses minimum horizontal width");
            stable("short preview");
            fontPreview("short", true, true, false);
            check(!api.status().includes("SYN_T") && !api.status().includes("Synthetic app")
                && !api.status().includes("org.example.Chat"), "status excludes app title and desktop identity");
            IslandState.notifyRich("Synthetic app", I18n.language==="vi" ? "Tài liệu đã cập nhật" : "Document has been updated",
                I18n.language==="vi" ? "Bản mới đã sẵn sàng để xem." : "New version is ready to view.", "org.example.Chat", "");
        } },
        { delay: Theme.motion + 120, run: function() {
            fontPreview("medium", true, true, false);
            check(islandShell.width>248 && islandShell.width<Math.min(560,surfaceW-16),
                "medium content uses content-driven intermediate width");
            IslandState.notifyRich("Synthetic app", "SYNTHETIC_STATUS_TITLE " +
                (I18n.language==="vi" ? "Thông tin mới dành cho cả nhóm ".repeat(4) : "Long group update for everyone ".repeat(4)),
                "SYNTHETIC_STATUS_BODY " +
                (I18n.language==="vi" ? "Vui lòng xem lại tài liệu tiếng Việt với nhiều dấu. ".repeat(7) : "Long natural language excerpt for everyone. ".repeat(9)),
                "org.example.Chat", "");
        } },
        { delay: Theme.motion + 120, run: function() {
            const value = result();
            check(value.mode==="notification" && value.pill.width===Math.min(560,surfaceW-16) && value.pill.height===78,
                "long content clamps width and retains height");
            stable("long preview");
            fontPreview("long", true, true, true);
            check(!api.status().includes("SYNTHETIC_STATUS_BODY"), "status excludes body");
            IslandState.notifyRich("Synthetic app", "", I18n.language==="vi" ? "Đã gửi một ảnh" : "Sent an image", "org.example.Chat", "");
        } },
        { delay: Theme.motion + 120, run: function() {
            fontPreview("body-only", false, true, false);
            IslandState.notifyRich("Synthetic app", "", "", "org.example.Chat", "");
        } },
        { delay: Theme.motion + 120, run: function() {
            fontPreview("generic", true, false, false);
            const title = namedItem(islandShell,"notification-title");
            check(!!title && title.text===I18n.tr("New notification"), "generic fallback follows system locale");
            check(api.openPanel("notifications"), "explicit notification history handoff accepted");
            check(!IslandState.notificationActive && !IslandState.notificationTitle && !IslandState.notificationBody,
                "handoff clears text immediately");
        } },
        { delay: Theme.motion + 180, run: function() {
            check(bridgeCalls.length===1 && bridgeCalls[0]==="notifications", "native history bridge called once");
            settled("collapsed");
            IslandState.mouseChanged(false);
            check(IslandState.notifyRich("Synthetic app", "TOGGLE_PRIVATE_TITLE", "TOGGLE_PRIVATE_BODY", "org.example.Chat", ""),
                "active preview before disabling");
            check(NotificationPreference.setEnabled(false), "preference accepts explicit disable");
            const value = result();
            check(value.notificationsEnabled===false && !value.notificationsSafe && !value.notificationActive,
                "root disables worker/status/active preview together");
            check(!IslandState.notificationApp && !IslandState.notificationTitle && !IslandState.notificationBody
                && !IslandState.notificationDesktopEntry && !IslandState.notificationIconFile,
                "disable clears all ephemeral notification fields");
            check(!IslandState.notifyRich("Synthetic app", "Rejected", "Rejected", "org.example.Chat", ""),
                "disabled preference rejects arrival");
            check(!api.status().includes("TOGGLE_PRIVATE") && !api.status().includes("org.example.Chat"),
                "toggle status never exposes notification content");
            check(NotificationPreference.setEnabled(true), "preference accepts immediate re-enable");
        } },
        { delay: Theme.motion + 180, run: function() {
            check(result().notificationsEnabled===true && !result().notificationActive,
                "re-enable never resurrects a previous preview");
            check(!NotificationPreference.saving && !NotificationPreference.storageError,
                "rapid off/on persists final boolean");
            settled("collapsed");
            check(samples > 30 && unstableSamples===0, "fixed reserve and centered geometry during notification morph");
            check(samples > 30 && badMaskSamples===0, "mask bindings track pill geometry");
            console.log("SHELL_TEST_RESULT checks=" + checkCount + " failures=" + failCount +
                " reservedTop=" + compactZone + " surface=" + surfaceW + "x" + surfaceH +
                " sampledFrames=" + samples);
            Qt.exit(failCount ? 1 : 0);
        } }
    ]
''' + suffix[end:]
assert s.rstrip().endswith("}")
s = s.rstrip()[:-1] + suffix + "\n}\n"
p.with_name("shell-adapter-test.qml").write_text(s)
