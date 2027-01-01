import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Scope {
    id: bridge
    signal failed(string panel)
    signal opened(string panel)
    signal screenshotRequested()
    property string target: ""
    property string executable: ""
    property string spectacleExecutable: ""
    property bool hasScreencopy: false
    property bool discovered: false
    property string pendingPanel: ""
    property bool pendingAlert: false
    readonly property bool available: executable.length > 0
    readonly property bool screenshotAvailable: spectacleExecutable.length > 0 || (available && hasScreencopy)
    property bool statusVisible: false
    property bool schemeVisible: false
    property bool wallpaperVisible: false
    property string outputName: ""
    readonly property bool sessionAvailable: available
    readonly property bool sessionBusy: sessionRunner.running
    readonly property var sessionVerbs: ({
        "lock": "lock",
        "suspend": "lock-and-suspend",
        "logout": "logout",
        "reboot": "reboot",
        "powerOff": "shutdown"
    })
    readonly property var wallpapers: wallpaperService.wallpapers
    readonly property string wallpaperCurrent: wallpaperService.current
    readonly property bool wallpaperAvailable: wallpaperService.available
    readonly property bool wallpaperBusy: wallpaperService.busy
    WallpaperService {
        id: wallpaperService
        executable: bridge.executable
        outputName: bridge.outputName
        observing: bridge.wallpaperVisible
        onFailed: reason => bridge.failed("wallpaper:" + reason)
    }

    property bool dndAvailable: false
    property bool dndEnabled: false
    property string themeMode: ""
    property string themeConfiguredMode: ""
    readonly property bool themeAvailable: themeMode === "dark" || themeMode === "light"

    readonly property var themeSchemes: schemeChooser.schemes
    readonly property string currentThemeId: schemeChooser.currentId
    readonly property string configuredThemeId: schemeChooser.configuredId
    readonly property bool schemeAvailable: schemeChooser.available
    readonly property bool schemeBusy: schemeChooser.busy
    readonly property bool schemePreviewBusy: schemeChooser.previewBusy
    readonly property string themeWallpaperUrl: schemeChooser.wallpaperPreviewUrl
    PaletteChooserService {
        id: schemeChooser
        executable: bridge.executable
        mode: bridge.themeMode
        observing: bridge.schemeVisible
        onFailed: reason => bridge.failed(reason)
    }
    function refreshSchemes(): void { schemeChooser.refresh(); }
    function selectScheme(id: string): bool { return schemeChooser.select(id); }


    readonly property bool nightLightAvailable: nightLight.available
    readonly property bool nightLightEnabled: nightLight.running
    readonly property bool nightLightConfigured: nightLight.configured
    readonly property int nightLightTemperature: nightLight.temperature
    KineticNightLight { id: nightLight }

    readonly property var panels: ({
        "launcher": ["panel-toggle", "launcher"],
        "calculator": ["panel-toggle", "launcher", "/calc"],
        "clipboard": ["panel-toggle", "clipboard"],
        "wallpaper": ["panel-toggle", "wallpaper"],
        "wallhaven": ["panel-toggle", "noctalia/wallhaven:browser"],
        "session": ["panel-toggle", "session"],
        "control-center": ["panel-toggle", "control-center"],
        "notifications": ["panel-open", "control-center", "notifications"],
        "network": ["panel-open", "control-center", "network"],
        "bluetooth": ["panel-open", "control-center", "bluetooth"],
        "audio": ["panel-open", "control-center", "audio"],
        "power": ["panel-open", "control-center", "power"],
        "settings": ["settings-open"],
        "theme": ["settings-open"]
    })

    function findExecutable(): void {
        if (!discovery.running) {
            discovered = false;
            discovery.running = true;
        }
    }

    function open(panel: string): void {
        if (panel === "screenshot") {
            if (spectacleExecutable.length) {
                Quickshell.execDetached([spectacleExecutable, "--region"]);
                screenshotRequested();
                return;
            }
            if (available && hasScreencopy && !process.running) {
                target = panel;
                process.command = [executable, "msg", "screenshot-region", "--no-pipe-to-command"];
                process.running = true;
                return;
            }
            failed(panel);
            return;
        }
        if (!Object.prototype.hasOwnProperty.call(panels, panel)) {
            failed(panel);
            return;
        }
        if (process.running) {
            // One toggle in flight; duplicate would close the new panel.
            pendingPanel = target !== panel ? panel : "";
            return;
        }
        if (!available) {
            pendingPanel = panel;
            if (discovered) findExecutable();
            return;
        }
        target = panel;
        // Wallhaven uses the already-configured Floating Noctalia panel.
        process.command = [executable, "msg"].concat(panels[panel]);
        process.running = true;
    }

    function refreshStatus(): void {
        if (!available) {
            if (discovered) findExecutable();
        } else {
            if (!dndReader.running && !dndSetter.running) dndReader.running = true;
            if (!themeReader.running && !themeSetter.running) themeReader.running = true;
            if (!themeConfigReader.running && !themeSetter.running) themeConfigReader.running = true;
        }
        nightLight.refresh();
    }

    function toggleDnd(): void {
        if (!available || !dndAvailable || dndSetter.running) return;
        dndSetter.command = [executable, "msg", "notification-dnd-set", dndEnabled ? "off" : "on"];
        dndSetter.running = true;
    }

    function canSessionAction(action: string): bool {
        return sessionAvailable && !sessionBusy && Object.prototype.hasOwnProperty.call(sessionVerbs, action);
    }

    // Non-lock session actions require explicit confirmation; never auto-retry.
    function sessionAction(action: string, confirmed: bool): bool {
        if (!canSessionAction(action) || (action !== "lock" && confirmed !== true)) return false;
        sessionRunner.action = action;
        sessionRunner.command = [executable, "msg", "session", sessionVerbs[action]];
        sessionRunner.running = true;
        return true;
    }

    function refreshWallpapers(): void { wallpaperService.refresh(); }
    function applyWallpaper(path: string): bool { return wallpaperService.apply(path); }

    function setTheme(mode: string): bool {
        if (!available || !themeAvailable || themeSetter.running || !["dark", "light", "auto"].includes(mode))
            return false;
        themeSetter.command = [executable, "msg", "theme-mode-set", mode];
        themeSetter.running = true;
        return true;
    }

    function toggleTheme(): void {
        if (!available || !themeAvailable || themeSetter.running) return;
        themeSetter.command = [executable, "msg", "theme-mode-toggle"];
        themeSetter.running = true;
    }

    function toggleNightLight(): void { nightLight.toggle(); }

    function timerFinished(): void {
        if (!available) {
            pendingAlert = true;
            if (discovered) findExecutable();
            return;
        }
        if (alert.running) return;
        alert.command = [executable, "msg", "notification-show", "Dynamic Island", I18n.tr("Timer has finished.")];
        alert.running = true;
    }

    function flush(): void {
        if (pendingPanel.length && !process.running) {
            const panel = pendingPanel;
            pendingPanel = "";
            if (available) open(panel);
            else {
                console.warn("Island: Noctalia is not installed; cannot open " + panel);
                failed(panel);
            }
        }
        if (pendingAlert && !alert.running) {
            pendingAlert = false;
            if (available) timerFinished();
            else console.info("Island: timer finished (Noctalia unavailable)");
        }
    }

    Component.onCompleted: findExecutable()
    onStatusVisibleChanged: { if (statusVisible) refreshStatus(); }
    Timer { running: bridge.statusVisible && bridge.available; repeat: true; interval: 4000; onTriggered: bridge.refreshStatus() }

    Process {
        id: discovery
        // Detect Spectacle/screencopy read-only; start selector only on explicit request.
        command: ["sh", "-c", "p=$(command -v noctalia-kwe) && printf 'noctalia=%s\\n' \"$p\"; "
            + "p=$(command -v spectacle) && printf 'spectacle=%s\\n' \"$p\"; "
            + "if [ -n \"$WAYLAND_DISPLAY\" ] && command -v wayland-info >/dev/null && command -v timeout >/dev/null; then "
            + "if timeout 2s wayland-info 2>/dev/null | grep -q 'zwlr_screencopy_manager_v1'; then printf 'screencopy=1\\n'; fi; fi; exit 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const noctalia = lines.find(line => line.startsWith("noctalia="));
                const spectacle = lines.find(line => line.startsWith("spectacle="));
                bridge.executable = noctalia ? noctalia.slice(9) : "";
                bridge.spectacleExecutable = spectacle ? spectacle.slice(10) : "";
                bridge.hasScreencopy = lines.includes("screencopy=1");
            }
        }
        onExited: code => {
            if (code !== 0) {
                bridge.executable = "";
                bridge.spectacleExecutable = "";
                bridge.hasScreencopy = false;
            }
            bridge.discovered = true;
            Qt.callLater(bridge.flush);
            if (bridge.statusVisible && bridge.available) Qt.callLater(bridge.refreshStatus);
        }
    }

    Process {
        id: dndReader
        property bool repeatRead: false
        command: bridge.available ? [bridge.executable, "msg", "notification-dnd-status"] : []
        stdout: StdioCollector {
            onStreamFinished: {
                const value = text.trim();
                bridge.dndAvailable = value === "on" || value === "off";
                bridge.dndEnabled = value === "on";
            }
        }
        onExited: code => {
            if (code !== 0) bridge.dndAvailable = false;
            if (repeatRead) {
                repeatRead = false;
                Qt.callLater(() => { dndReader.running = true; });
            }
        }
    }
    Process {
        id: dndSetter
        stdout: StdioCollector { id: dndSetterAck }
        onExited: code => {
            if (code !== 0 || dndSetterAck.text.trim() !== "ok") bridge.failed("dnd");
            if (dndReader.running) dndReader.repeatRead = true;
            else dndReader.running = true;
        }
    }
    Process {
        id: themeReader
        property bool repeatRead: false
        command: bridge.available ? [bridge.executable, "msg", "theme-mode-get"] : []
        stdout: StdioCollector {
            onStreamFinished: {
                const value = text.trim();
                bridge.themeMode = value === "dark" || value === "light" ? value : "";
            }
        }
        onExited: code => {
            if (code !== 0) bridge.themeMode = "";
            if (repeatRead) {
                repeatRead = false;
                Qt.callLater(() => { themeReader.running = true; });
            }
        }
    }
    Process {
        id: themeConfigReader
        property bool repeatRead: false
        command: bridge.available ? [bridge.executable, "msg", "config-get", "theme.mode"] : []
        stdout: StdioCollector {
            onStreamFinished: {
                // The setter requested a fresh read; do not publish the pre-commit result.
                if (themeConfigReader.repeatRead) return;
                const value = text.trim().replace(/^["']|["']$/g, "");
                bridge.themeConfiguredMode = ["dark", "light", "auto"].includes(value) ? value : "";
            }
        }
        onExited: code => {
            if (code !== 0) bridge.themeConfiguredMode = "";
            if (repeatRead) {
                repeatRead = false;
                Qt.callLater(() => { themeConfigReader.running = true; });
            }
        }
    }
    Process {
        id: themeSetter
        stdout: StdioCollector { id: themeSetterAck }
        onExited: code => {
            if (code !== 0 || themeSetterAck.text.trim() !== "ok") bridge.failed("theme");
            if (themeReader.running) themeReader.repeatRead = true;
            else themeReader.running = true;
            if (themeConfigReader.running) themeConfigReader.repeatRead = true;
            else themeConfigReader.running = true;
        }
    }

    Process {
        id: sessionRunner
        stdout: StdioCollector { id: sessionRunnerAck }
        property string action: ""
        onExited: code => {
            if (code !== 0 || sessionRunnerAck.text.trim() !== "ok") bridge.failed("session:" + action);
        }
    }

    Process {
        id: alert
        stdout: StdioCollector { id: alertAck }
        onExited: code => {
            if (code !== 0 || alertAck.text.trim() !== "ok") console.warn("Island: Noctalia could not send the timer notification");
        }
    }

    Process {
        id: process
        stdout: StdioCollector { id: processAck }
        onExited: code => {
            if (code !== 0 || processAck.text.trim() !== "ok") {
                console.warn("Island: Noctalia did not open " + bridge.target);
                bridge.failed(bridge.target);
            } else if (bridge.target === "screenshot") bridge.screenshotRequested();
            else bridge.opened(bridge.target);
            Qt.callLater(bridge.flush);
        }
    }
}
