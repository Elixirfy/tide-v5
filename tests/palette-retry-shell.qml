//@ pragma AppId local.dynamic-island.palette-retry-test
import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    id: test
    property int stage: 0
    property int elapsed: 0
    property int failures: 0
    readonly property string rootDir: Quickshell.env("ISLAND_PALETTE_RETRY_DIR")
    PaletteChooserService {
        id: choice
        executable: "noctalia-kwe"
    }
    Process { id: simulate }
    function action(verb: string): void {
        simulate.command = ["noctalia-kwe","simulate",verb];
        simulate.running = true;
    }
    function assert(ok: bool, label: string): void {
        console.log((ok ? "TEST PASS: " : "TEST FAIL: ") + label);
        if (!ok) failures++;
    }
    function next(): void { stage++; elapsed=0; }
    function check(ok: bool, label: string): bool {
        if (ok) return true;
        if (elapsed > 6500) { assert(false,label); Qt.quit(); }
        return false;
    }
    function primary(): string { return choice.schemes[0].colors[0] || ""; }
    function artwork(): string { return choice.wallpaperPreviewUrl || ""; }
    Timer {
        running: true; repeat: true; interval: 50
        onTriggered: {
            test.elapsed += interval;
            switch (test.stage) {
            case 0:
                choice.observing=true;
                test.next(); break;
            case 1:
                if (!test.check(!choice.busy&&!choice.previewBusy&&choice.available&&test.elapsed>500,"initial preview finished")) return;
                test.assert(test.primary()===""&&test.artwork()==="","failed process with valid JSON does not expose swatches/art");
                test.action("success"); test.next(); break;
            case 2:
                if (simulate.running||test.elapsed<4300||choice.busy||choice.previewBusy)return;
                test.assert(test.primary()===""&&test.artwork()==="","periodic status does not repeatedly retry failed same key");
                choice.observing=false; choice.observing=true;
                test.next(); break;
            case 3:
                if (!test.check(test.primary()==="#123456"&&!choice.previewBusy,"reopen retries same failed key"))return;
                test.assert(test.artwork().endsWith("/first.png"),"successful retry publishes same-file artwork");
                test.action("change");test.next();break;
            case 4:
                if (simulate.running)return;
                choice.refresh();test.next();break;
            case 5:
                if (!test.check(test.primary()==="#aabbcc"&&!choice.previewBusy,"external wallpaper palette updates"))return;
                test.assert(test.artwork().includes("%23")&&test.artwork().includes("%25")&&test.artwork().includes("%F0%9F"),"external wallpaper updates authoritative Unicode artwork");
                test.action("invalid-generator");test.next();break;
            case 6:
                if (simulate.running)return;
                choice.refresh();test.next();break;
            case 7:
                if (!test.check(!choice.busy&&!choice.wallpaperConfigured&&test.elapsed>400,"invalid generator observed"))return;
                test.assert(test.primary()===""&&test.artwork()==="","invalid generator clears stale swatches/art");
                test.action("invalid-active");test.next();break;
            case 8:
                if (simulate.running)return;
                choice.refresh();test.next();break;
            case 9:
                if (!test.check(!choice.busy&&!choice.available,"daemon unavailable"))return;
                test.assert(test.primary()===""&&test.artwork()==="","unavailable native source clears preview");
                test.action("restore");test.next();break;
            case 10:
                if (simulate.running)return;
                choice.refresh();test.next();break;
            case 11:
                if (!test.check(choice.available&&test.primary()==="#aabbcc"&&!choice.previewBusy,"native source recovery"))return;
                test.assert(test.artwork().includes("%23"),"artwork recovers with actual native source");
                test.assert(failures===0,"all functional recovery checks");
                console.log("TEST PALETTE RETRY COMPLETE");Qt.quit();break;
            }
        }
    }
}
