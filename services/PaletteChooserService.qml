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
        if (!busy) readInfo();
    }

    function readInfo(): void {
        if (!executable.length || reading) {
            if (!executable.length) { currentId = ""; configuredId = ""; committing = false; }
            return;
        }
        reading = true;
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

    function parseInfo(text: string): void {
        const data = {};
        for (const line of text.split("\u0000")) {
            const equals = line.indexOf("=");
            if (equals > 0) data[line.slice(0,equals)] = value(line.slice(equals+1));
        }
        const match = /^(builtin|wallpaper|community|custom)\s+([^\x00-\x1f\x7f]+)$/.exec(data.active || "");
        if (!match) {
            currentId = "";
            configuredId = "";
            wallpaperConfigured = false;
            return;
        }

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
        if (previewKey !== wallpaperPath + "|" + wallpaperPreset + "|" + pureBlack) {
            wallpaperVariants = null;
            changedPreview.restart();
        }
    }

    function previewWallpaper(): void {
        if (!available || preview.running) return;
        const key = wallpaperPath + "|" + wallpaperPreset + "|" + pureBlack;
        if (key === previewKey) return;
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

    function parsePreview(text: string): void {
        try {
            const root = JSON.parse(text);
            const modes = {};
            for (const mode of ["dark","light"]) {
                const p = root[mode];
                const colors = [p.primary,p.secondary,p.tertiary,p.error];
                if (![p.surface,...colors].every(c => /^#[0-9a-f]{6}$/i.test(c))) return;
                modes[mode] = {surface:p.surface,colors:colors};
            }
            // Discard preview for a superseded source key.
            if (pendingPreviewKey === wallpaperPath + "|" + wallpaperPreset + "|" + pureBlack) {
                wallpaperVariants = modes;
                previewKey = pendingPreviewKey;
            }
        } catch (_) {}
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
        stdout: StdioCollector { id: infoOutput }
        onExited: code => {
            if (code === 0) chooser.parseInfo(infoOutput.text);
            else {
                chooser.currentId = "";
                chooser.configuredId = "";
                chooser.wallpaperConfigured = false;
            }
            chooser.reading = false;
            chooser.committing = false;
        }
    }
    Process {
        id: preview
        stdout: StdioCollector { onStreamFinished: chooser.parsePreview(text) }
        onExited: {
            // Unavailable preview stays empty; retry only a new key.
            if (chooser.pendingPreviewKey === chooser.wallpaperPath + "|" + chooser.wallpaperPreset + "|" + chooser.pureBlack)
                chooser.previewKey = chooser.pendingPreviewKey;
            else changedPreview.restart();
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
    Timer { id: refreshAfterSet; interval: 1; onTriggered: chooser.readInfo() }
    Timer { running: chooser.observing && chooser.executable.length > 0
        repeat: true; interval: 4000; onTriggered: chooser.refresh() }
}
