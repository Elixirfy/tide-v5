import QtQuick
import Quickshell
import Quickshell.Io
import "BuiltinPaletteSwatches.js" as Builtin

Scope {
    id: chooser
    property string executable: ""
    property string mode: "dark"
    property bool observing: false
    property bool reading: false
    property bool committing: false
    property string currentId: ""
    property string configuredId: ""
    property bool wallpaperConfigured: false
    property string wallpaperPreset: "m3-content"
    property string wallpaperPath: ""
    property bool pureBlack: false
    property var wallpaperVariants: null
    property string previewKey: ""
    property string pendingPreviewKey: ""
    property bool explicitPreviewRetry: false
    property double previewRetryAfter: 0
    readonly property string sourceKey: wallpaperPath + "|" + wallpaperPreset + "|" + pureBlack
    // Publish artwork from the same verified current file as generated swatches.
    readonly property string wallpaperPreviewUrl: available && wallpaperConfigured && wallpaperVariants && previewKey === sourceKey
        ? "file://" + wallpaperPath.split("/").map(encodeURIComponent).join("/") : ""
    readonly property var wallpaperIds: ["m3-tonal-spot", "m3-content", "m3-fruit-salad", "m3-rainbow",
        "m3-monochrome", "vibrant", "faithful", "soft", "dysfunctional", "muted"]
    readonly property bool available: executable.length > 0 && currentId.length > 0
    readonly property bool busy: reading || committing
    readonly property bool previewBusy: preview.running
    readonly property var schemes: {
        const actualMode = mode === "light" ? "light" : "dark";
        const w = wallpaperVariants ? wallpaperVariants[actualMode] : null;
        const list = [{
            id: "wallpaper:" + wallpaperPreset, name: "Wallpaper", source: "wallpaper",
            preset: wallpaperPreset, colors: w?.colors || [], surface: w?.surface || "", selectable: wallpaperConfigured
        }];
        for (const item of Builtin.entries) {
            const p = item[actualMode];
            list.push({ id: "builtin:" + item.name, name: item.name, source: "builtin", preset: item.name,
                colors: p.colors, surface: p.surface, selectable: true });
        }
        for (const key of [configuredId, currentId]) {
            if (!key || list.some(item => item.id === key)) continue;
            const colon = key.indexOf(":");
            list.unshift({id: key, name: key.slice(colon + 1), source: key.slice(0, colon),
                preset: key.slice(colon + 1), colors: [], surface: "", selectable: false});
        }
        return list;
    }
    signal failed(string reason)

    function value(text: string): string {
        const v = text.trim();
        if (v.startsWith("\"") && v.endsWith("\"")) {
            try { return String(JSON.parse(v)); } catch (_) { return ""; }
        }
        return v.startsWith("'") && v.endsWith("'") ? v.slice(1,-1) : v;
    }

    onObservingChanged: { if (observing) refresh(); }
    onExecutableChanged: { if (observing) refresh(); }

    function refresh(): void {
        if (reading) { reader.retryPreview = true; return; }
        if (!committing) readInfo(true);
    }

    function clearInfo(): void {
        currentId = "";
        configuredId = "";
        wallpaperConfigured = false;
        wallpaperPath = "";
        wallpaperVariants = null;
        previewKey = "";
        explicitPreviewRetry = false;
        changedPreview.stop();
    }

    function readInfo(retryPreview: bool): void {
        if (!executable.length || reading) {
            if (!executable.length) { clearInfo(); committing = false; }
            return;
        }
        reading = true;
        reader.retryPreview = retryPreview;
        reader.command = ["sh", "-c",
            "n=$1; "
            + "active=$(\"$n\" msg color-scheme-get 2>/dev/null) || exit 2; printf 'active=%s\\0' \"$active\"; "
            + "source=$(\"$n\" msg config-get theme.source 2>/dev/null); printf 'source=%s\\0' \"$source\"; "
            + "case \"$source\" in builtin|\\\"builtin\\\"|\\'builtin\\'|'error: path not found: theme.source') key=builtin;; "
            + "community|\\\"community\\\"|\\'community\\') key=community_palette;; "
            + "custom|\\\"custom\\\"|\\'custom\\') key=custom_palette;; *) key=;; esac; "
            + "if [ -n \"$key\" ]; then printf 'preset=%s\\0' \"$(\"$n\" msg config-get theme.$key 2>/dev/null)\"; fi; "
            + "printf 'wallpaperPreset=%s\\0' \"$(\"$n\" msg config-get theme.wallpaper_scheme 2>/dev/null)\"; "
            + "printf 'wallpaper=%s\\0' \"$(\"$n\" msg wallpaper-get 2>/dev/null)\"; "
            + "printf 'pureBlack=%s\\0' \"$(\"$n\" msg config-get theme.pure_black_dark 2>/dev/null)\"",
            "dynamic-island-palette-info", executable];
        reader.running = true;
    }

    function parseInfo(text: string, retryPreview: bool): void {
        const data = {};
        for (const line of text.split("\u0000")) {
            const equals = line.indexOf("=");
            if (equals > 0) data[line.slice(0,equals)] = value(line.slice(equals+1));
        }
        const match = /^(builtin|wallpaper|community|custom)\s+([^\x00-\x1f\x7f]+)$/.exec(data.active || "");
        if (!match) { clearInfo(); return; }

        // Missing settings use Noctalia 5.8 defaults, not the active favorite.
        const generator = data.wallpaperPreset === "error: path not found: theme.wallpaper_scheme"
            ? "m3-content" : data.wallpaperPreset;
        wallpaperConfigured = wallpaperIds.includes(generator);
        if (wallpaperConfigured) wallpaperPreset = generator;
        const source = data.source === "error: path not found: theme.source" ? "builtin" : data.source;
        const preset = source === "wallpaper" ? (wallpaperConfigured ? generator : "")
            : source === "builtin" && data.preset === "error: path not found: theme.builtin" ? "Noctalia" : data.preset;
        configuredId = ["builtin","wallpaper","community","custom"].includes(source) && preset
            && !preset.startsWith("error:") && !/[\x00-\x1f\x7f]/.test(preset) ? source + ":" + preset : "";
        currentId = match[1] + ":" + match[2].trim();

        let path = data.wallpaper || "";
        if (path.startsWith("~/")) path = (Quickshell.env("HOME") || "") + path.slice(1);
        wallpaperPath = path.startsWith("/") && !/[\x00-\x1f\x7f]/.test(path) ? path : "";
        pureBlack = data.pureBlack === "true";
        if (!wallpaperConfigured) {
            wallpaperVariants = null;
            previewKey = "";
            explicitPreviewRetry = false;
            changedPreview.stop();
        } else if (previewKey !== sourceKey) {
            wallpaperVariants = null;
            explicitPreviewRetry = false;
            changedPreview.interval = 100;
            changedPreview.restart();
        } else if (retryPreview && wallpaperPath && !wallpaperVariants) {
            // Only a deliberate refresh/reopen retries a failed same-key preview.
            explicitPreviewRetry = true;
            changedPreview.interval = Math.max(100, previewRetryAfter - Date.now());
            changedPreview.restart();
        }
    }

    function previewWallpaper(): void {
        if (!available || !wallpaperConfigured || preview.running) return;
        const key = sourceKey;
        const retry = explicitPreviewRetry && !wallpaperVariants;
        explicitPreviewRetry = false;
        if (key === previewKey && !retry) return;
        wallpaperVariants = null;
        if (!wallpaperPath.length) { previewKey = key; return; }
        // Read-only wallpaper palette preview; bounded time/size, no theme write/upload.
        preview.command = ["sh", "-c",
            "[ -f \"$2\" ] && [ -r \"$2\" ] || exit 2; "
            + "size=$(stat -c %s -- \"$2\" 2>/dev/null) || exit 2; [ \"$size\" -le 67108864 ] || exit 2; "
            + "if [ \"$4\" = true ]; then exec timeout 6s \"$1\" theme \"$2\" --scheme \"$3\" --both --pure-black; "
            + "else exec timeout 6s \"$1\" theme \"$2\" --scheme \"$3\" --both; fi",
            "dynamic-island-palette-preview", executable, wallpaperPath, wallpaperPreset, String(pureBlack)];
        pendingPreviewKey = key;
        preview.running = true;
    }

    function parsePreview(text: string): bool {
        try {
            const root = JSON.parse(text);
            const modes = {};
            for (const mode of ["dark","light"]) {
                const p = root[mode];
                const colors = [p.primary,p.secondary,p.tertiary,p.error];
                if (![p.surface,...colors].every(c => typeof c === "string" && /^#[0-9a-f]{6}$/i.test(c))) return false;
                modes[mode] = {surface:p.surface,colors:colors};
            }
            wallpaperVariants = modes;
            return true;
        } catch (_) { return false; }
    }

    function select(id: string): bool {
        if (!available || busy) return false;
        const selected = schemes.find(item => item.id === id && item.selectable);
        if (!selected) return false;
        committing = true;
        // Re-read the generator at commit time, preserving external changes.
        setter.command = selected.source === "wallpaper"
            ? ["sh", "-c", "v=$(\"$1\" msg config-get theme.wallpaper_scheme 2>/dev/null); "
                + "v=${v#\\\"}; v=${v%\\\"}; v=${v#\\'}; v=${v%\\'}; "
                + "if [ \"$v\" = 'error: path not found: theme.wallpaper_scheme' ]; then v=m3-content; fi; "
                + "case \"$v\" in " + wallpaperIds.join("|") + ") exec \"$1\" msg color-scheme-set wallpaper \"$v\";; *) exit 2;; esac",
                "dynamic-island-wallpaper-source", executable]
            : [executable, "msg", "color-scheme-set", selected.source, selected.preset];
        setter.running = true;
        return true;
    }

    Process {
        id: reader
        property bool retryPreview: false
        stdout: StdioCollector { id: infoOutput }
        onExited: code => {
            if (code === 0) chooser.parseInfo(infoOutput.text, retryPreview);
            else chooser.clearInfo();
            chooser.reading = false;
            chooser.committing = false;
        }
    }
    Process {
        id: preview
        stdout: StdioCollector { id: previewOutput }
        onExited: code => {
            // Ignore stale/failed process output even if it looked like valid JSON.
            if (chooser.available && chooser.wallpaperConfigured && chooser.pendingPreviewKey === chooser.sourceKey) {
                const success = code === 0 && chooser.parsePreview(previewOutput.text);
                chooser.previewKey = chooser.pendingPreviewKey;
                chooser.previewRetryAfter = success ? 0 : Date.now() + 1000;
                if (!success) chooser.wallpaperVariants = null;
            } else if (chooser.available && chooser.wallpaperConfigured) {
                changedPreview.interval = 100;
                changedPreview.restart();
            }
        }
    }
    Process {
        id: setter
        stdout: StdioCollector { id: setOutput }
        onExited: code => {
            if (code !== 0 || setOutput.text.trim() !== "ok") chooser.failed("palette");
            // Hold the commit lock through authoritative readback.
            refreshAfterSet.restart();
        }
    }
    Timer { id: changedPreview; interval: 100; onTriggered: chooser.previewWallpaper() }
    Timer { id: refreshAfterSet; interval: 1; onTriggered: chooser.readInfo(false) }
    Timer { running: chooser.observing && chooser.executable.length > 0
        repeat: true; interval: 4000; onTriggered: { if (!chooser.busy) chooser.readInfo(false); } }
}
