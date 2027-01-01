//@ pragma AppId local.dynamic-island.palette-test
import QtQuick
import Quickshell
import Quickshell.Io
import "config"

ShellRoot {
    id: test
    property int stage: 0
    property int elapsed: 0
    readonly property string fixtureDir: Quickshell.env("PALETTE_FIXTURE_DIR")
    Process { id: update }

    function equal(value, wanted): bool { return Qt.colorEqual(value, wanted); }
    function state(): string {
        return "matching=" + Theme.matchingPalettes + " dark=" + Theme.darkMode + " subtle=" + Theme.subtleCard + " surfaceEq=" + equal(Theme.surface,"#fc17202b") + " source=" + Theme.paletteSource + " surface=" + Theme.surface + " card=" + Theme.card
            + " text=" + Theme.text + " accent=" + Theme.accent + " muted=" + Theme.muted
            + " ink=" + Theme.accentInk + " stroke=" + Theme.stroke + " negative=" + Theme.negative;
    }
    function check(ok, label): bool {
        if (ok) return true;
        if (elapsed > 5000) { console.error("TEST FAIL: " + label + " " + state()); Qt.quit(); }
        return false;
    }
    function pass(label): void {
        console.log("TEST PASS: " + label + " " + state());
        stage++;
        elapsed = 0;
    }
    function fixture(mode: string, both: bool): void {
        const q = Theme.configHome + "/qt6ct/colors/noctalia.conf";
        const k = Theme.dataHome + "/color-schemes/noctalia.colors";
        update.command = ["sh", "-c", "cp \"$1/$2.conf\" \"$3.tmp\" && mv \"$3.tmp\" \"$3\"; "
            + "if [ \"$5\" = yes ]; then cp \"$1/$2.colors\" \"$4.tmp\" && mv \"$4.tmp\" \"$4\"; fi",
            "palette-fixture-swap", fixtureDir, mode, q, k, both ? "yes" : "no"];
        update.running = true;
    }
    Timer {
        running: true
        repeat: true
        interval: 50
        onTriggered: {
            test.elapsed += interval;
            switch (test.stage) {
            case 0:
                if (!test.check(Theme.matchingPalettes && Theme.darkMode
                    && test.equal(Theme.surface, "#fc17202b") && test.equal(Theme.card, "#304357")
                    && test.equal(Theme.subtleCard,"#24323f") && test.equal(Theme.text,"#eef4fa")
                    && test.equal(Theme.accent,"#9ecbff") && test.equal(Theme.muted,"#a5b4c5")
                    && test.equal(Theme.accentInk,"#17324c") && test.equal(Theme.stroke,"#53687d")
                    && test.equal(Theme.negative,"#ffb0aa"), "exact synthetic default palette")) return;
                test.fixture("light", true);
                test.pass("exact synthetic default palette");
                break;
            case 1:
                if (!test.check(Theme.matchingPalettes && !Theme.darkMode && test.equal(Theme.accent,"#834d21")
                    && test.equal(Theme.surface,"#fcf9f4eb") && test.equal(Theme.text,"#221e1b")
                    && test.equal(Theme.accentInk,"#ffffff") && test.equal(Theme.negative,"#b3261e"),
                    "atomic dark to light switch")) return;
                test.fixture("dark", false);
                test.pass("atomic dark to light switch");
                break;
            case 2:
                if (!test.check(Theme.paletteSource === "qt6ct" && Theme.darkMode
                    && test.equal(Theme.accent,"#4edbc9") && test.equal(Theme.surface,"#fc0d1918")
                    && test.equal(Theme.text,"#dbeee9"), "single updated template overrides stale partner")) return;
                const path = Theme.dataHome + "/color-schemes/noctalia.colors";
                update.command = ["sh","-c","cp \"$1/dark.colors\" \"$2.tmp\" && mv \"$2.tmp\" \"$2\"",
                    "palette-kde-only", fixtureDir, path];
                update.running = true;
                test.pass("single updated template overrides stale partner");
                break;
            case 3:
                if (!test.check(Theme.matchingPalettes && Theme.paletteSource === "kde"
                    && test.equal(Theme.accent,"#4edbc9") && test.equal(Theme.accentInk,"#09221d")
                    && test.equal(Theme.negative,"#ffb2a4"), "reunified chromatic wallpaper palette")) return;
                if (!test.check(Theme.contrast(Theme.accentInk,Theme.accent)>=4.5
                    && Theme.contrast(Theme.text,Theme.surface)>=4.5, "readable contrast")) return;
                test.pass("reunified wallpaper palette and contrast");
                console.log("TEST PALETTE COMPLETE");
                Qt.quit();
                break;
            }
        }
    }
}
