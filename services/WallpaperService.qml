import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    property string executable: ""
    property string outputName: ""
    property bool observing: false
    property string pendingApply: ""
    property string pendingOutput: ""
    property string pendingReadback: ""
    property int authorityEpoch: 0
    property string current: ""
    property string directory: ""
    property string catalogDirectory: ""
    property bool scanDefaultDirectory: false
    property var wallpapers: []
    property bool refreshPending: false
    property bool scanPending: false
    readonly property bool busy: metadata.running || scanner.running || setter.running || scanPending
        || pendingApply.length > 0 || pendingReadback.length > 0
    readonly property bool available: executable.length > 0 && wallpapers.length > 0
    readonly property string safeOutput: /^[A-Za-z0-9_-]+$/.test(outputName) ? outputName : ""
    signal failed(string reason)
    signal applied(string path)

    function decode(value: string): string {
        const v = value.trim();
        try {
            if (v.startsWith("\"") && v.endsWith("\"")) return JSON.parse(v);
            if (v.startsWith("'") && v.endsWith("'")) return v.slice(1, -1);
        } catch (_) { return ""; }
        return v;
    }

    function localPath(value: string): string {
        let path = decode(value);
        if (typeof path !== "string" || /[\x00-\x1f\x7f]/.test(path)) return "";
        if (path.startsWith("~/")) path = Quickshell.env("HOME") + path.slice(1);
        // No shell expansion, remote URLs, or relative path assumptions.
        return path.startsWith("/") ? path : "";
    }

    function imagePath(path: string): bool {
        return /\.(?:png|jpe?g|webp|bmp|gif)$/i.test(path);
    }

    function fileUrl(path: string): string {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    onObservingChanged: {
        if (observing && !busy) refresh();
        else if (!observing) refreshPending = false;
    }
    onBusyChanged: { if (!busy && refreshPending) refreshTimer.restart(); }
    onOutputNameChanged: invalidateAuthority()
    onExecutableChanged: invalidateAuthority()

    function invalidateAuthority(): void {
        authorityEpoch++;
        wallpapers = [];
        current = "";
        directory = "";
        catalogDirectory = "";
        scanDefaultDirectory = false;
        if (pendingApply || pendingReadback) failed("output");
        pendingApply = "";
        pendingReadback = "";
        if (observing && executable.length) {
            refreshPending = true;
            refreshTimer.restart();
        }
    }

    function refresh(): void {
        if (!executable.length) return;
        if (busy) { refreshPending = true; return; }
        readMetadata();
    }

    function readMetadata(): void {
        if (!executable.length) { reject("metadata"); return; }
        metadata.epoch = authorityEpoch;
        // Native mode is resolved dark/light even if configured mode is auto.
        // Missing optional settings differ from a transport/config failure.
        metadata.command = ["sh", "-c",
            "n=$1; m=$2; key() { v=$(\"$n\" msg config-get \"$2\" 2>/dev/null); rc=$?; "
            + "if [ \"$rc\" = 0 ]; then printf '%s=%s\\0' \"$1\" \"$v\"; "
            + "elif [ \"$v\" = \"error: path not found: $2\" ]; then printf '%s=\\0' \"$1\"; "
            + "else return 2; fi; }; "
            + "if [ -n \"$m\" ]; then c=$(\"$n\" msg wallpaper-get \"$m\" 2>/dev/null) || exit 2; "
            + "else c=$(\"$n\" msg wallpaper-get 2>/dev/null) || exit 2; fi; printf 'current=%s\\0' \"$c\"; "
            + "mode=$(\"$n\" msg theme-mode-get 2>/dev/null) || exit 2; "
            + "case \"$mode\" in dark|light) printf 'mode=%s\\0' \"$mode\";; *) exit 2;; esac; "
            + "key directory wallpaper.directory || exit 2; "
            + "key dark wallpaper.directory_dark || exit 2; "
            + "key light wallpaper.directory_light || exit 2; "
            + "pm=$(\"$n\" msg config-get wallpaper.per_monitor_directories 2>/dev/null); rc=$?; "
            + "if [ \"$rc\" != 0 ]; then [ \"$pm\" = 'error: path not found: wallpaper.per_monitor_directories' ] || exit 2; pm=false; fi; "
            + "case \"$pm\" in true|false) ;; *) exit 2;; esac; "
            + "if [ \"$pm\" = true ] && [ -n \"$m\" ]; then "
            + "key monitor wallpaper.monitor.\"$m\".directory || exit 2; "
            + "key monitorDark wallpaper.monitor.\"$m\".directory_dark || exit 2; "
            + "key monitorLight wallpaper.monitor.\"$m\".directory_light || exit 2; fi",
            "dynamic-island-wallpapers", executable, safeOutput];
        metadata.running = true;
    }

    function acceptMetadata(text: string): bool {
        const result = {};
        for (const line of text.split("\u0000")) {
            const split = line.indexOf("=");
            if (split > 0) result[line.slice(0, split)] = line.slice(split + 1);
        }
        if (result.current === undefined || !["dark", "light"].includes(result.mode)) return false;
        const rawCurrent = decode(result.current);
        if (rawCurrent && !rawCurrent.startsWith("color:") && !localPath(result.current)) return false;
        for (const key of ["directory", "dark", "light", "monitor", "monitorDark", "monitorLight"]) {
            const value = result[key] || "";
            if (decode(value) && !localPath(value)) return false;
        }
        current = localPath(result.current);
        const mode = result.mode;
        const monitorMode = localPath((mode === "dark" ? result.monitorDark : result.monitorLight) || "");
        const globalMode = localPath((mode === "dark" ? result.dark : result.light) || "");
        // Match Noctalia's exact-connector precedence: monitor mode, monitor base, global mode, global base.
        directory = monitorMode || localPath(result.monitor || "") || globalMode || localPath(result.directory || "");
        // Empty settings use Noctalia's XDG Pictures default, not the current file's parent.
        scanDefaultDirectory = !directory;
        return true;
    }

    function scan(): void {
        scanPending = false;
        if (scanner.running) return;
        if (metadata.epoch !== authorityEpoch) { refreshTimer.restart(); return; }
        scanner.epoch = authorityEpoch;
        scanner.command = ["/usr/bin/timeout", "4s", "/usr/bin/python3",
            decodeURIComponent(String(Qt.resolvedUrl("wallpaper_scan.py")).replace(/^file:\/\//, "")),
            directory, current, scanDefaultDirectory ? "default" : "configured", catalogDirectory]
            .concat(wallpapers.slice(0, 40).map(entry => entry.path));
        scanner.running = true;
    }

    function acceptScan(text: string): bool {
        const delimiter = text.indexOf("\u0000");
        if (delimiter < 0) return false;
        const actual = text.slice(0, delimiter);
        if (actual && (!actual.startsWith("/") || /[\x00-\x1f\x7f]/.test(actual))) return false;
        directory = actual;
        catalogDirectory = actual;
        acceptPaths(text.slice(delimiter + 1));
        return true;
    }

    function acceptPaths(text: string): void {
        const paths = [];
        const seen = new Set();
        for (const s of text.split("\u0000")) {
            // Reject control characters; percent-encode local path segments.
            if (!s.startsWith("/") || /[\x00-\x1f\x7f]/.test(s) || !imagePath(s) || seen.has(s)
                || (s !== current && s.includes("  "))) continue;
            seen.add(s);
            paths.push(s);
            if (paths.length >= 40) break;
        }
        // Reopening the picker must not rebuild an identical path model.
        if (paths.length === wallpapers.length && paths.every((path, i) => path === wallpapers[i].path)) return;
        wallpapers = paths.map(path => ({ path: path, url: fileUrl(path), name: path.slice(path.lastIndexOf("/") + 1) }));
    }

    function apply(path: string): bool {
        if (busy || !available || !wallpapers.some(item => item.path === path)) return false;
        if ((!safeOutput && Quickshell.screens.length > 1) || path.includes("  ")) return false;
        // Revalidate the authoritative directory/current/model before executing a queued commit.
        pendingApply = path;
        pendingOutput = safeOutput;
        readMetadata();
        return true;
    }

    function commitValidated(): void {
        const path = pendingApply;
        pendingApply = "";
        if (pendingOutput !== safeOutput || !wallpapers.some(item => item.path === path)) {
            failed("stale");
            return;
        }
        if (current === path) { applied(path); return; }
        setter.targetPath = path;
        setter.epoch = authorityEpoch;
        setter.command = ["sh", "-c",
            "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ -r \"$3\" ] || exit 2; "
            + "real=$(realpath -e -- \"$3\") || exit 2; normal=$(realpath -ms -- \"$3\") || exit 2; [ \"$real\" = \"$normal\" ] || exit 2; "
            + "if [ -n \"$2\" ]; then exec \"$1\" msg wallpaper-set \"$2\" \"$3\"; else exec \"$1\" msg wallpaper-set \"$3\"; fi",
            "dynamic-island-wallpaper-apply", executable, pendingOutput, path];
        setter.running = true;
    }

    function reject(reason: string): void {
        wallpapers = [];
        current = "";
        directory = "";
        catalogDirectory = "";
        scanDefaultDirectory = false;
        pendingApply = "";
        pendingReadback = "";
        failed(reason);
        refreshTimer.restart();
    }

    function followup(): void {
        if (!refreshPending) return;
        if (busy) return;
        refreshPending = false;
        refresh();
    }

    Timer { id: scanTimer; interval: 25; onTriggered: service.scan() }
    Timer { id: refreshTimer; interval: 80; onTriggered: service.followup() }
    Timer {
        running: service.observing && service.executable.length > 0
        repeat: true
        interval: 4000
        onTriggered: { if (!service.busy) service.refresh(); }
    }

    Process {
        id: metadata
        property int epoch: 0
        stdout: StdioCollector { id: metadataOutput }
        onExited: code => {
            if (epoch !== service.authorityEpoch) {
                refreshTimer.restart();
            } else if (code !== 0 || !service.acceptMetadata(metadataOutput.text)) {
                service.reject("metadata");
            } else {
                service.scanPending = true;
                scanTimer.restart();
            }
        }
    }
    Process {
        id: scanner
        property int epoch: 0
        stdout: StdioCollector { id: scannerOutput }
        onExited: code => {
            if (epoch !== service.authorityEpoch) {
                refreshTimer.restart();
                return;
            }
            if (code !== 0 || !service.acceptScan(scannerOutput.text)) {
                service.reject("scan");
                return;
            }
            if (service.pendingReadback) {
                const path = service.pendingReadback;
                service.pendingReadback = "";
                if (service.current === path) service.applied(path);
                else service.failed("readback");
            } else if (service.pendingApply) service.commitValidated();
            refreshTimer.restart();
        }
    }
    Process {
        id: setter
        property string targetPath: ""
        property int epoch: 0
        stdout: StdioCollector { id: setOutput }
        onExited: code => {
            if (epoch !== service.authorityEpoch) { refreshTimer.restart(); return; }
            // An empty EOF can return exit zero from the native CLI. Only a real ack
            // followed by authoritative readback is an accepted commit.
            if (code !== 0 || setOutput.text.trim() !== "ok") service.failed("apply");
            else service.pendingReadback = targetPath;
            service.readMetadata();
        }
    }
}
