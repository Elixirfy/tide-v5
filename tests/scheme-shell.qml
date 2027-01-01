//@ pragma AppId local.dynamic-island.scheme-sync-test
import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    id: test
    readonly property string phase: Quickshell.env("ISLAND_SCHEME_PHASE")
    property int stage: phase === "external" ? 50 : phase === "failure" ? 60 : 0
    property int elapsed: 0
    property int failures: 0
    PaletteChooserService {
        id: choice
        executable: "noctalia-kwe"
        mode: test.phase === "failure" ? "light" : "dark"
        onFailed: _ => test.failures++
    }
    Process { id: simulate }
    function external(command): void {
        simulate.command = ["noctalia-kwe", "simulate"].concat(command);
        simulate.running = true;
    }
    function complete(): void { console.log("TEST SCHEME COMPLETE"); Qt.quit(); }
    function pass(label): void { console.log("TEST PASS: " + label); stage++; elapsed = 0; }
    function check(ok, label): bool {
        if (ok) return true;
        if (elapsed > 6500) {
            console.error("TEST FAIL: " + label + " active=" + choice.currentId
                + " global=" + choice.configuredId + " busy=" + choice.busy
                + " failed=" + failures + " generator=" + choice.wallpaperPreset);
            Qt.quit();
        }
        return false;
    }
    function actual(id: string, global: string): bool {
        return !choice.busy && choice.currentId === id && choice.configuredId === global;
    }
    Timer {
        running: true; repeat: true; interval: 50
        onTriggered: {
            test.elapsed += interval;
            switch(test.stage) {
            case 50:
                choice.observing = true;
                test.stage = 51; test.elapsed = 0;
                break;
            case 51:
                if (!test.check(test.actual("wallpaper:vibrant","wallpaper:vibrant"), "external phase initial state")) return;
                test.external(["source","builtin","Nord"]);
                test.stage = 6; test.elapsed = 0;
                break;
            case 60:
                choice.observing = true;
                test.stage = 61; test.elapsed = 0;
                break;
            case 61:
                if (!test.check(test.actual("builtin:Ayu","builtin:Ayu"), "failure phase initial state")) return;
                test.external(["fail-next"]);
                test.stage = 11; test.elapsed = 0;
                break;
            case 0:
                choice.observing = true;
                test.pass("visible picker requests read-only discovery");
                break;
            case 1:
                if (!test.check(test.actual("wallpaper:m3-monochrome","wallpaper:m3-monochrome")
                    && choice.schemes.length === 11 && choice.schemes[0].colors.length === 4,
                    "actual wallpaper generator fixture and ten builtins")) return;
                const cat = choice.schemes.find(item=>item.name === "Catppuccin");
                if (!test.check(cat.colors[0] === "#cba6f7" && cat.surface === "#1e1e2e", "exact dark swatches")) return;
                choice.mode = "light";
                test.pass("initial effective and configured source, exact dark swatches");
                break;
            case 2:
                if (!test.check(choice.schemes.find(item=>item.name === "Catppuccin")?.colors[0] === "#8839ef", "light swatches")) return;
                if (!test.check(!choice.select("community:unverified") && !choice.select("builtin:unknown"), "selection allowlist")) return;
                if (!test.check(choice.select("builtin:Catppuccin") && choice.busy
                    && !choice.select("wallpaper:m3-monochrome"), "explicit builtin, busy lock")) return;
                test.pass("light swatches, strict allowlist, rapid second commit rejected");
                break;
            case 3:
                if (!test.check(test.actual("builtin:Catppuccin","builtin:Catppuccin"), "fixed scheme readback")) return;
                choice.observing = false;
                test.external(["generator","vibrant"]);
                test.pass("wallpaper-generated -> named preset updates Noctalia global source");
                break;
            case 4:
                if (!test.check(!simulate.running, "external generator changed")) return;
                if (!test.check(choice.wallpaperPreset === "m3-monochrome"
                    && choice.select("wallpaper:m3-monochrome") && choice.busy
                    && !choice.select("builtin:Nord"), "stale displayed generator commit")) return;
                test.pass("wallpaper click reads latest actual configured generator");
                break;
            case 5:
                if (!test.check(test.actual("wallpaper:vibrant","wallpaper:vibrant")
                    && choice.wallpaperPreset === "vibrant", "dynamic source readback")) return;
                test.pass("named preset -> wallpaper-generated, external generator retained");
                test.complete();
                break;
            case 6:
                if (!test.check(!simulate.running && test.actual("builtin:Nord","builtin:Nord"), "external selection refresh while shown")) return;
                test.external(["favorite","wallpaper","m3-content"]);
                test.pass("visible picker follows external Noctalia selection, no write");
                break;
            case 7:
                if (!test.check(!simulate.running && test.actual("wallpaper:m3-content","builtin:Nord"), "active favorite override")) return;
                const configured = choice.schemes.find(item=>item.id === "wallpaper:vibrant");
                const effective = choice.schemes.find(item=>item.id === "wallpaper:m3-content");
                if (!test.check(configured?.selectable && effective && !effective.selectable
                    && choice.select("wallpaper:vibrant"), "favorite doesn't replace global generator")) return;
                test.pass("favorite override: expose effective source and unchanged configured generator");
                break;
            case 8:
                if (!test.check(test.actual("wallpaper:m3-content","wallpaper:vibrant"), "global commit under favorite override")) return;
                test.external(["clear-favorite"]);
                test.pass("explicit selection updates global source without rewriting saved favorite");
                break;
            case 9:
                if (!test.check(!simulate.running && test.actual("wallpaper:vibrant","wallpaper:vibrant"), "favorite release")) return;
                if (!test.check(choice.select("builtin:Ayu"), "next fixed commit")) return;
                test.pass("favorite ends, Island follows latest global choice");
                break;
            case 10:
                if (!test.check(test.actual("builtin:Ayu","builtin:Ayu"), "latest named preset")) return;
                test.pass("dynamic -> fixed again, latest explicit successful commit wins");
                test.complete();
                break;
            case 11:
                if (!test.check(!simulate.running && !choice.busy, "failed command fixture ready")) return;
                if (!test.check(choice.select("wallpaper:vibrant"), "attempt failed commit")) return;
                test.pass("attempt explicit failing set");
                break;
            case 12:
                if (!test.check(test.failures === 1 && test.actual("builtin:Ayu","builtin:Ayu"), "failed readback")) return;
                choice.observing = false;
                test.external(["source","wallpaper","vibrant"]);
                test.pass("failed command reports failure and authoritative unchanged source");
                break;
            case 13:
                if (!test.check(!simulate.running && test.elapsed >= 4300
                    && test.actual("builtin:Ayu","builtin:Ayu"), "no closed picker polling")) return;
                choice.observing = true;
                test.pass("closed picker does not poll; reopening requests source read");
                break;
            case 14:
                if (!test.check(test.actual("wallpaper:vibrant","wallpaper:vibrant"), "reopen authoritative readback")) return;
                if (!test.check(choice.mode === "light", "display mode unchanged")) return;
                test.pass("reopen displays actual external theme, display mode unchanged");
                test.complete();
                break;
            }
        }
    }
}
