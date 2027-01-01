import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    property string executable: ""
    property string outputName: ""
    property string current: ""
    property string directory: ""
    property var wallpapers: []
    property bool refreshPending: false
    property bool scanPending: false
    readonly property bool busy: metadata.running || scanner.running || setter.running || scanPending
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

    function refresh(): void {
        if (!executable.length) return;
        if (busy) { refreshPending = true; return; }
        // Read effective wallpaper keys only when picker opens.
        metadata.command = ["sh", "-c",
            "n=$1; m=$2; key() { \"$n\" msg config-get \"$1\" 2>/dev/null || :; }; "
            + "if [ -n \"$m\" ]; then c=$(\"$n\" msg wallpaper-get \"$m\" 2>/dev/null) || c=; "
            + "else c=$(\"$n\" msg wallpaper-get 2>/dev/null) || c=; fi; printf 'current=%s\\0' \"$c\"; "
            + "printf 'directory=%s\\0' \"$(key wallpaper.directory)\"; "
            + "printf 'dark=%s\\0' \"$(key wallpaper.directory_dark)\"; "
            + "printf 'light=%s\\0' \"$(key wallpaper.directory_light)\"; "
            + "printf 'mode=%s\\0' \"$(key theme.mode)\"; "
            + "pm=$(key wallpaper.per_monitor_directories); "
            + "if [ \"$pm\" = true ] && [ -n \"$m\" ]; then "
            + "printf 'monitor=%s\\0' \"$(key wallpaper.monitor.\"$m\".directory)\"; "
            + "printf 'monitorDark=%s\\0' \"$(key wallpaper.monitor.\"$m\".directory_dark)\"; "
            + "printf 'monitorLight=%s\\0' \"$(key wallpaper.monitor.\"$m\".directory_light)\"; fi",
            "dynamic-island-wallpapers", executable, safeOutput];
        metadata.running = true;
    }

    function acceptMetadata(text: string): void {
        const result = {};
        for (const line of text.split("\u0000")) {
            const split = line.indexOf("=");
            if (split > 0) result[line.slice(0, split)] = line.slice(split + 1);
        }
        current = localPath(result.current || "");
        const mode = decode(result.mode || "");
        const base = localPath(result.monitor || "") || localPath(result.directory || "");
        const specific = mode === "dark" ? localPath(result.monitorDark || "") || localPath(result.dark || "")
            : mode === "light" ? localPath(result.monitorLight || "") || localPath(result.light || "") : "";
        directory = specific || base;
        // No known directory: show current file, never guess Pictures.
        if (directory === "/" || directory === Quickshell.env("HOME")) directory = "";
    }

    function scan(): void {
        scanPending = false;
        if (scanner.running) return;
        scanner.command = ["sh", "-c",
            "d=$1; c=$2; "
            + "case \"$c\" in *.[pP][nN][gG]|*.[jJ][pP][gG]|*.[jJ][pP][eE][gG]|*.[wW][eE][bB][pP]|*.[bB][mM][pP]|*.[gG][iI][fF]) "
            + "[ -f \"$c\" ] && [ ! -L \"$c\" ] && [ -r \"$c\" ] && printf '%s\\0' \"$c\";; esac; "
            + "[ -n \"$d\" ] || exit 0; real=$(realpath -e -- \"$d\" 2>/dev/null) || exit 0; "
            + "normal=$(realpath -ms -- \"$d\" 2>/dev/null) || exit 0; [ \"$normal\" = \"$real\" ] || exit 0; "
            + "[ -d \"$real\" ] && [ \"$real\" != / ] && [ \"$real\" != \"$HOME\" ] || exit 0; "
            + "find -P \"$real\" -maxdepth 1 -type f -readable "
            + "\\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' \\) -print0 "
            + "| head -z -n 40 | sort -z",
            "dynamic-island-wallpaper-scan", directory, current];
        scanner.running = true;
    }

    function acceptPaths(text: string): void {
        const paths = [];
        const seen = new Set();
        for (const s of text.split("\u0000")) {
            // Reject control characters; percent-encode local path segments.
            if (!s.startsWith("/") || /[\x00-\x1f\x7f]/.test(s) || !imagePath(s) || seen.has(s)) continue;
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
        if (!safeOutput && Quickshell.screens.length > 1) return false;
        // Apply only current model path; recheck file, pass literal argv.
        setter.targetPath = path;
        setter.command = ["sh", "-c",
            "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ -r \"$3\" ] || exit 2; "
            + "if [ -n \"$2\" ]; then exec \"$1\" msg wallpaper-set \"$2\" \"$3\"; else exec \"$1\" msg wallpaper-set \"$3\"; fi",
            "dynamic-island-wallpaper-apply", executable, safeOutput, path];
        setter.running = true;
        return true;
    }

    function followup(): void {
        if (!refreshPending) return;
        if (busy) { refreshTimer.restart(); return; }
        refreshPending = false;
        refresh();
    }

    Timer { id: scanTimer; interval: 25; onTriggered: service.scan() }
    Timer { id: refreshTimer; interval: 80; onTriggered: service.followup() }

    Process {
        id: metadata
        stdout: StdioCollector { onStreamFinished: service.acceptMetadata(text) }
        onExited: code => {
            if (code !== 0) {
                service.wallpapers = [];
                service.current = "";
                service.directory = "";
                service.failed("metadata");
                refreshTimer.restart();
            } else {
                service.scanPending = true;
                scanTimer.restart();
            }
        }
    }
    Process {
        id: scanner
        stdout: StdioCollector { onStreamFinished: service.acceptPaths(text) }
        onExited: code => {
            if (code !== 0) {
                service.wallpapers = [];
                service.failed("scan");
            }
            refreshTimer.restart();
        }
    }
    Process {
        id: setter
        property string targetPath: ""
        onExited: code => {
            if (code !== 0) service.failed("apply");
            else service.applied(targetPath);
            // Read back Noctalia's actual accepted wallpaper.
            service.refreshPending = true;
            refreshTimer.restart();
        }
    }
}
