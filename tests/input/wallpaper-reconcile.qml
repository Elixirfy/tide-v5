import QtQuick
import QtTest
import Quickshell
import "components"

ShellRoot {
    id: root
    property int checks: 0
    property int failures: 0
    property int stage: 0
    property bool shown: true

    function model(paths) {
        const art = ["01-mist.svg", "02-dunes.svg", "03-night.svg", "04-pines.svg", "05-water.svg"];
        return paths.map(path => ({path:path, name:path, url:Qt.resolvedUrl("sample-wallpapers/" + art["ABCDE".indexOf(path) % art.length] )}));
    }
    QtObject {
        id: control
        property var wallpapers: root.model(["A", "B", "C", "D", "E"])
        property string wallpaperCurrent: "A"
        readonly property bool wallpaperAvailable: wallpapers.length > 0
        property bool wallpaperBusy: false
        property string pending: ""
        property var requests: []
        property var writes: []
        property string configuredThemeId: "builtin:Nord"
        property string currentThemeId: configuredThemeId
        function refreshWallpapers(): void {}
        function applyWallpaper(path): bool {
            if (wallpaperBusy || !wallpapers.some(row => row.path === path) || path === wallpaperCurrent) return false;
            requests = requests.concat(path);
            pending = path;
            wallpaperBusy = true;
            return true;
        }
        function readback(): void {
            writes = writes.concat(pending);
            wallpaperCurrent = pending;
        }
        function complete(paths): void {
            wallpapers = root.model(paths);
            pending = "";
            wallpaperBusy = false;
        }
        function fail(paths, authoritative): void {
            wallpaperCurrent = authoritative;
            complete(paths);
        }
    }

    FloatingWindow {
        implicitWidth: 920
        implicitHeight: 246
        color: "#20242c"
        WallpaperView {
            id: picker
            anchors.fill: parent
            shown: root.shown
            control: control
            onBackRequested: root.shown = false
        }
    }

    TestEvent { id: events }
    function check(name, ok): void {
        checks++;
        if (!ok) failures++;
        console.log(ok ? "PASS" : "FAIL", name, JSON.stringify({focus:picker.focusedPath,
            selection:picker.selection, destination:picker.visualDestination, position:picker.visualPosition,
            moving:picker.carouselMoving, center:center(picker), current:control.wallpaperCurrent,
            model:control.wallpapers.map(row=>row.path), requests:control.requests, writes:control.writes}));
    }
    function center(item): string {
        if (!item || !item.visible) return "";
        if (item.objectName==="wallpaper-carousel-card" && Math.abs(item.carouselDistance)<.01)
            return item.entry?.path || "";
        for (const child of (item.children || [])) {
            const result=center(child);
            if (result) return result;
        }
        return "";
    }
    function key(code): void {
        check("QtTest key "+code,events.keyClick(code,Qt.NoModifier,10));
    }
    function consistent(path): bool {
        const index=control.wallpapers.findIndex(row=>row.path===path);
        if (index<0) return false;
        const n=control.wallpapers.length;
        return picker.focusedPath===path && picker.preview?.path===path && picker.selection===index
            && ((picker.visualDestination % n)+n)%n===index && center(picker)===path
            && !picker.carouselMoving;
    }
    Timer {
        interval: 500; repeat: true; running: true
        onTriggered: {
            switch(root.stage++) {
            case 0:
                root.check("open starts at authoritative current",root.consistent("A"));
                root.key(Qt.Key_Right); root.key(Qt.Key_Right); root.key(Qt.Key_Left); root.key(Qt.Key_Right);
                root.check("rapid reverse remains animated and focused by path",picker.focusedPath==="C"&&picker.carouselMoving);
                break;
            case 1:
                root.check("selected C settles before Apply",root.consistent("C")&&!picker.previewApplied);
                root.key(Qt.Key_Return); root.key(Qt.Key_Return);
                root.check("repeated Apply while pending requests only selected C",control.requests.join()==="C"&&control.wallpaperBusy);
                control.readback();
                root.check("actual readback does not change selected old coordinate",picker.focusedPath==="C"&&picker.previewApplied);
                break;
            case 2:
                control.complete(["C","A","B","D","E"]);
                root.check("current prepend immediately rebases visual destination",picker.visualDestination===0&&picker.focusedPath==="C");
                break;
            case 3:
                root.check("in-place applied C visually centered after current prepend",root.consistent("C")&&picker.previewApplied&&!picker.canApply);
                root.check("fixed theme unchanged",control.currentThemeId==="builtin:Nord");
                root.key(Qt.Key_Left);
                break;
            case 4:
                root.check("navigation after rebase reaches E",root.consistent("E")&&!picker.previewApplied);
                root.key(Qt.Key_Return);root.key(Qt.Key_Return);
                root.key(Qt.Key_Right);
                root.check("navigate during pending E keeps deliberate new C preview",
                    control.requests.join()==="C,E"&&control.wallpaperBusy&&picker.focusedPath==="C");
                control.readback();
                break;
            case 5:
                control.complete(["E","A","B","C","D"]);
                root.check("readback immediately rebases later C coordinate",picker.visualDestination===3&&picker.focusedPath==="C");
                control.configuredThemeId="wallpaper:m3-monochrome";
                break;
            case 6:
                root.check("E readback/reorder retains later C preview centered",root.consistent("C")
                    && !picker.previewApplied && control.wallpaperCurrent==="E" && control.writes.join()==="C,E");
                root.check("wallpaper-derived theme untouched",control.currentThemeId==="wallpaper:m3-monochrome");
                root.key(Qt.Key_Return);
                root.check("C stale request is queued not written",control.pending==="C"&&control.writes.join()==="C,E");
                control.fail(["D","A","E"],"D");
                root.check("shrink and new authoritative path immediately rebase",picker.visualDestination===0&&picker.focusedPath==="D");
                break;
            case 7:
                root.check("removed stale focused path selects actual D after count shrinks",root.consistent("D")
                    && picker.previewApplied && control.writes.join()==="C,E");
                root.key(Qt.Key_Right);
                root.check("normal navigation uses animation",picker.carouselMoving&&picker.focusedPath==="A");
                control.wallpapers=root.model(["D","A","E"]);
                root.check("identical path-order metadata refresh does not cancel motion",picker.carouselMoving);
                break;
            case 8:
                root.check("settled path A is centered after metadata refresh",root.consistent("A"));
                root.key(Qt.Key_Right); root.key(Qt.Key_Left);
                root.check("rapid reversal after shrink retains intended A",picker.focusedPath==="A");
                break;
            case 9:
                root.check("rapid reversal settled without writing",root.consistent("A")&&control.writes.join()==="C,E");
                root.shown=false;
                control.wallpaperCurrent="E";
                control.wallpapers=root.model(["E","B","A","D","C"]);
                root.shown=true;
                break;
            case 10:
                root.check("reopen starts at current E",root.consistent("E")&&picker.previewApplied);
                root.check("only two explicit accepted writes",control.writes.join()==="C,E"&&control.requests.join()==="C,E,C");
                console.log("WALLPAPER_RECONCILE_RESULT checks="+root.checks+" failures="+root.failures);
                Qt.exit(root.failures ? 1 : 0);
                break;
            }
        }
    }
}
