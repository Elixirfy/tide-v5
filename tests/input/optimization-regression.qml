import QtQuick
import Quickshell
import "components"
import "services"

// Local synthetic catalogs/paths only; no app, wallpaper or device is opened.
ShellRoot {
    id: root
    property int failures: 0
    property int assertions: 0
    property int wallpaperChanges: 0
    property date testNow: new Date(2027, 0, 1, 10, 0, 0)
    readonly property var queries: ["", "a", "browser", "shared dev", "alpha", "al",
        "  GAMMA ", "tool 01", "design tool", "café", "việt", "name", "not found",
        "gpu", "  shared   browser  ", "delta", "café shared", "alpha browser", "shared", "βeta"]

    function check(ok, label): void {
        ++assertions;
        if (!ok) { ++failures; console.error("OPTIMIZATION_FAIL", label); }
    }
    WallpaperService { id: wallpaper; onWallpapersChanged: ++root.wallpaperChanges }
    FloatingWindow {
        implicitWidth: 1280
        implicitHeight: 720
        LauncherView { id: launcher; width: 520; height: 424; shown: false; active: false; visible: false }
        CalendarView { id: calendar; width: 408; height: 355; now: root.testNow; shown: false; visible: false }
    }

    function catalog(n, duplicates): var {
        const names = ["Alpha Browser", "βeta Developer", "Gamma Tool", "Delta Name", "Café Design",
            "Việt Tool", "GPU Tool", "Name Browser", "Shared App"];
        const result = [];
        for (let i = 0; i < n; i++) {
            const j = (i * 73 + 31) % n;
            result.push({ id: i, name: i % 71 === 0 ? "" : names[j % names.length] + " "
                    + String(duplicates ? j % 97 : j).padStart(4, "0"),
                comment: i % 2 ? "shared browser" : "design tool",
                genericName: i % 3 ? "name dev" : "gpu",
                keywords: i % 2 ? ["alpha", "βeta"] : ["shared", "café"],
                noDisplay: i % 17 === 0, icon: "", runInTerminal: false });
        }
        return result;
    }
    function previousResult(values, text): string {
        // Reference implementation retains old QV4 tie behavior.
        const query = text.toLocaleLowerCase().trim();
        const found = values.filter(entry => {
            if (!entry || entry.noDisplay || !entry.name) return false;
            const haystack = [entry.name, entry.comment, entry.genericName, ...(entry.keywords || [])]
                .join(" ").toLocaleLowerCase();
            return !query || query.split(/\s+/).every(word => haystack.includes(word));
        });
        found.sort((a, b) => {
            if (query) {
                const ap = a.name.toLocaleLowerCase().startsWith(query);
                const bp = b.name.toLocaleLowerCase().startsWith(query);
                if (ap !== bp) return ap ? -1 : 1;
            }
            return a.name.localeCompare(b.name);
        });
        return found.slice(0, 100).map(item => item.id).join(",");
    }
    function browse(n, duplicates): void {
        launcher.active = false;
        const values = catalog(n, duplicates);
        launcher.applicationSnapshot = values;
        launcher.active = true;
        for (const query of queries) {
            launcher.queryText = query;
            check(launcher.entries.map(item => item.id).join(",") === previousResult(values, query),
                "exact result/identity/order: " + n + " " + duplicates + " " + query);
        }
        launcher.queryText = "=2+3*4";
        check(launcher.calculatorMode && launcher.result.ok && String(launcher.result.value) === "14"
            && launcher.entries.length === 0, "calculator unchanged");
        launcher.queryText = "shared";
        values.unshift({id: -1, name: "Shared Browser New", comment: "shared", genericName: "", keywords: [], noDisplay: false, icon: ""});
        launcher.applicationSnapshot = values.slice();
        check(launcher.entries.map(item => item.id).join(",") === previousResult(values, "shared"),
            "snapshot refresh recomputes order");
        launcher.active = false;
        check(launcher.entries.length === 0, "hidden launcher drops results");
    }
    function collectCells(item, out): void {
        if (item.day !== undefined && typeof item.today === "boolean") out.push(item);
        for (const child of item.children || []) collectCells(child, out);
    }
    function calendarAudit(): void {
        const cells = [];
        collectCells(calendar, cells);
        check(cells.length === 42, "all cells present");
        const selected = () => cells.filter(item => item.today).map(item => item.day.getDate()).join(",");
        check(selected() === "1", "initial today");
        for (let i = 1; i <= 120; i++) testNow = new Date(2027, 0, 1, 10, i, 0);
        check(selected() === "1", "same day as minutes update");
        testNow = new Date(2027, 0, 2, 0, 0, 0);
        check(selected() === "2", "today changes at midnight");
        calendar.step(1);
        check(selected() === "", "browsing next month doesn't mark unrelated day");
        calendar.step(-1);
        check(selected() === "2", "previous month restores correct today");
    }
    function wallpaperAudit(): void {
        const rows = Array.from({length: 40}, (_, i) => "/fixture/wall-" + i + ".png").join("\u0000");
        wallpaperChanges = 0;
        wallpaper.acceptPaths(rows);
        for (let i = 0; i < 10; i++) wallpaper.acceptPaths(rows);
        check(wallpaper.wallpapers.length === 40 && wallpaperChanges === 1,
            "identical paths do not rebuild capped model");
        wallpaper.acceptPaths("/fixture/new.png\u0000" + rows);
        check(wallpaper.wallpapers[0].path === "/fixture/new.png"
            && wallpaperChanges === 2 && wallpaper.wallpapers.length === 40,
            "changed ordered paths publish updated model");
        wallpaper.acceptPaths("relative.jpg\u0000/fixture/wall-1.png\u0000/fixture/wall-1.png\u0000/fixture/not.txt");
        check(wallpaper.wallpapers.length === 1 && wallpaper.wallpapers[0].path === "/fixture/wall-1.png",
            "original path validation and deduplication");
    }

    Timer {
        interval: 650
        running: true
        onTriggered: {
            try {
                root.browse(113, false);
                root.browse(1000, false);
                root.browse(1000, true);
                root.calendarAudit();
                root.wallpaperAudit();
            } catch (error) { root.check(false, String(error)); }
            console.log("OPTIMIZATION_REGRESSION:", root.assertions - root.failures, "/", root.assertions, "passed");
            Qt.exit(root.failures ? 1 : 0);
        }
    }
}
