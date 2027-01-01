//@ pragma AppId local.dynamic-island
//@ pragma Env QT_NO_XDG_DESKTOP_PORTAL = 1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "config"
import "state"
import "services"
import "components"

ShellRoot {
    id: root
    readonly property bool independentNotifications: Quickshell.env("TIDE_INDEPENDENT_NOTIFICATIONS") === "1"
    readonly property var ownedNotifications: independentNotifications ? independentLoader.item : null
    readonly property var notifications: independentNotifications ? ownedNotifications : notificationService

    function openNoctaliaPanel(panelName: string): bool {
        // The bridge executes only allowlisted, capability-checked UI intents.
        if (!["wallpaper", "wallhaven", "launcher", "clipboard", "notifications",
               "control-center", "session", "settings", "calculator", "theme",
               "network", "audio", "power", "bluetooth", "screenshot"].includes(panelName))
            return false;
        if (panelName === "notifications" && independentNotifications) {
            IslandState.show("controlCenter");
            if (ownedNotifications) ownedNotifications.setHistoryOpen(true);
            return true;
        }
        if (panelName === "screenshot" && !noctalia.screenshotAvailable)
            return false;
        IslandState.beginHandoff();
        // Let the Island shrink and return keyboard focus before the handoff.
        handoff.target = panelName;
        handoff.restart();
        return true; // Accepted/queued, not a claim of external success.
    }

    function cancelHandoff(): void {
        if (!handoff.running) return;
        handoff.stop();
        handoff.target = "";
        IslandState.finishHandoff();
    }

    KWinWorkspaces { id: workspaces }
    MediaService { id: mediaService }
    AudioService {
        id: audioService
        onChanged: (value, muted) => IslandState.osd("volume", value, muted)
    }
    BrightnessService {
        id: brightnessService
        outputName: panel.output?.name || ""
        onChanged: value => IslandState.osd("brightness", value, false)
    }
    BatteryService { id: batteryService }
    NetworkService { id: networkService }
    PrivacyService {
        id: privacyService
        revealIdentity: privacyGate.unlocked && islandShell.hover && islandShell.mode === "expanded"
    }
    PrivacyHoverGate {
        id: privacyGate
        executable: noctalia.executable
        observing: privacyService.available && privacyService.activeCount > 0
            && islandShell.hover && islandShell.mode === "expanded"
    }
    // Read-only Noctalia active snapshots; no competing daemon.
    NotificationService {
        id: notificationService
        enabled: !root.independentNotifications && NotificationPreference.enabled
        onArrived: (app, title, body, desktopEntry, verifiedIcon) => {
            if (!notificationService.safeToShow || !IslandState.notifyRich(app, title, body, desktopEntry, verifiedIcon))
                IslandState.dismissNotification();
        }
        onPreviewClosed: IslandState.dismissNotification()
        onUnsafe: IslandState.dismissNotification()
        onSafeToShowChanged: {
            if (!safeToShow) IslandState.dismissNotification();
        }
        onAvailableChanged: {
            if (!available) IslandState.dismissNotification();
        }
    }
    LazyLoader {
        id: independentLoader
        active: root.independentNotifications
        IndependentNotificationService {
            id: independentService
            previewEnabled: NotificationPreference.enabled
            onArrived: (app, title, body, desktopEntry, verifiedIcon) => {
                const shown = safeToShow && IslandState.notifyRich(app, title, body, desktopEntry, verifiedIcon);
                independentService.noteOfferResult(shown);
                if (!shown) IslandState.dismissNotification();
            }
            onPreviewClosed: IslandState.dismissNotification()
            onUnsafe: IslandState.dismissNotification()
        }
    }
    NoctaliaBridge {
        id: noctalia
        outputName: panel.output?.name || ""
        statusVisible: IslandState.baseMode === "controlCenter" || IslandState.baseMode === "theme"
        schemeVisible: IslandState.baseMode === "theme"
        wallpaperVisible: IslandState.baseMode === "wallpaper"
    }
    CountdownService {
        id: timerService
        onFinished: noctalia.timerFinished()
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    PanelWindow {
        id: panel
        readonly property var output: Quickshell.screens.find(screen => screen.name === Config.monitor)
            || Quickshell.screens[0] || null
        screen: output
        visible: output !== null
        anchors { top: true; left: true; right: true }
        // Stable envelope capped by the output, never by the current mode.
        implicitHeight: Math.max(1, Math.min(Theme.maxHeight, output?.height ?? Theme.maxHeight))
        // Reserve only the compact inset; expanded modes overlay the work area.
        readonly property int reservedZone: Config.reserveSpace
            ? Theme.edgeGap + Theme.heightFor("collapsed", false, false)
                + Math.max(0, Config.windowGap)
            : 0
        exclusionMode: Config.reserveSpace ? ExclusionMode.Normal : ExclusionMode.Ignore
        exclusiveZone: reservedZone
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "dynamic-island"
        WlrLayershell.keyboardFocus: IslandState.panelOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // Mask only the animated pill, including its notch/corner geometry.
        mask: Region {
            item: islandShell
            radius: islandShell.radius
            topLeftRadius: islandShell.topLeftRadius
            topRightRadius: islandShell.topRightRadius
        }

        IslandShell {
            id: islandShell
            now: clock.date
            workspace: workspaces
            media: mediaService
            audio: audioService
            brightness: brightnessService
            battery: batteryService
            network: networkService
            control: noctalia
            privacyCaptures: privacyService.available ? privacyService.captures : []
            privacyDetailsUnlocked: privacyGate.unlocked
            ownedNotifications: root.independentNotifications ? root.ownedNotifications : null
            independentNotifications: root.independentNotifications
            countdown: timerService
            onOpenPanel: panelName => root.openNoctaliaPanel(panelName)
        }
    }

    Timer {
        id: handoff
        property string target
        interval: Theme.motion + 20
        onTriggered: {
            const targetPanel = target;
            target = "";
            IslandState.finishHandoff();
            noctalia.open(targetPanel);
        }
    }

    Connections {
        target: IslandState
        function onBaseModeChanged() {
            // A deliberate reopen cancels the queued external handoff.
            if (IslandState.baseMode !== "collapsed") root.cancelHandoff();
            if (IslandState.baseMode !== "controlCenter" && root.ownedNotifications)
                root.ownedNotifications.setHistoryOpen(false);
        }
    }

    IpcHandler {
        target: "island"
        function ready(): bool { return panel.backingWindowVisible && panel.width > 0 && islandShell.width > 0; }
        function toggleControlCenter(): void { IslandState.toggle("controlCenter", "expanded"); }
        function toggleCalendar(): void { IslandState.toggle("calendar", "expanded"); }
        function toggleTimer(): void { IslandState.toggle("timer", "expanded"); }
        function toggleWorkspacePicker(): void { IslandState.toggle("workspacePicker", "expanded"); }
        function toggleLauncher(): void { IslandState.toggle("launcher", "expanded"); }
        function togglePower(): void { IslandState.toggle("power", "expanded"); }
        function toggleThemePage(): void { IslandState.toggle("theme", "expanded"); }
        function toggleWallpaperPicker(): void { IslandState.toggle("wallpaper", "expanded"); }
        function toggleExpanded(): void { IslandState.toggle("expanded", "collapsed"); }
        function openWallpaper(): void { root.openNoctaliaPanel("wallpaper"); }
        function openWallhaven(): void { root.openNoctaliaPanel("wallhaven"); }
        // Exposes only validated UI intents; accepted means queued for handoff.
        function openPanel(panel: string): bool { return root.openNoctaliaPanel(panel); }
        function triggerOsd(): void { IslandState.osd("volume", audioService.volume, audioService.muted); }
        // Smoke-test controls are visual-only; previewOsd never writes devices.
        function showMode(mode: string): bool {
            if (mode === "collapsed") root.cancelHandoff();
            else if (mode === IslandState.baseMode && mode === IslandState.mode) return true;
            return IslandState.show(mode);
        }
        function dismiss(): void {
            root.cancelHandoff();
            IslandState.show("collapsed");
        }
        function togglePinned(): void { IslandState.togglePinned(); }
        function previewOsd(kind: string, percent: int, muted: bool): bool {
            if (!["volume", "brightness"].includes(kind) || percent < 0 || percent > 100)
                return false;
            return IslandState.osd(kind, percent / 100, muted);
        }
        function switchWorkspace(index: int): bool {
            const desktop = workspaces.desktops[index - 1];
            return desktop ? workspaces.switchTo(desktop.uuid) : false;
        }
        function status(): string {
            return JSON.stringify({
                protocol: 1,
                ready: panel.backingWindowVisible && panel.width > 0 && islandShell.width > 0,
                outputs: Quickshell.screens.length,
                mode: IslandState.mode,
                baseMode: IslandState.baseMode,
                pinned: IslandState.pinned,
                pointerInside: IslandState.pointerInside,
                handoffPending: IslandState.handoffPending,
                panelEntryPending: IslandState.panelEntryPending,
                screen: panel.screen?.name || "",
                surface: { width: panel.width, height: panel.height },
                pill: { x: islandShell.x, y: islandShell.y, width: islandShell.width,
                    height: islandShell.height, radius: islandShell.radius },
                workspace: workspaces.desktops.findIndex(desktop => desktop.uuid === workspaces.current) + 1,
                workspaces: workspaces.desktops.length,
                media: mediaService.available,
                audio: audioService.available,
                brightness: brightnessService.available,
                battery: batteryService.available,
                network: networkService.available,
                noctalia: noctalia.available,
                screenshot: noctalia.screenshotAvailable,
                wallpaper: noctalia.wallpaperAvailable,
                theme: noctalia.themeAvailable,
                session: noctalia.sessionAvailable,
                notificationsEnabled: NotificationPreference.enabled,
                notificationsAvailable: notifications?.available ?? false,
                notificationsSafe: notifications?.safeToShow ?? false,
                independentNotifications: root.independentNotifications,
                notificationReceiverPid: ownedNotifications?.receiverPid ?? null,
                notificationDiagnostics: ownedNotifications?.diagnostics ?? null,
                notificationActive: IslandState.notificationActive,
                reservedTop: panel.reservedZone,
                timerRunning: timerService.running,
                timerSeconds: timerService.remainingSeconds
            });
        }
    }
}
