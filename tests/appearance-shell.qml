//@ pragma AppId local.dynamic-island.appearance-test
import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    id: test
    property int step: 0
    property int elapsed: 0
    property string wanted: ""
    NoctaliaBridge {
        id: control
        outputName: "TEST-1"
    }
    Process { id: fixture }

    function pass(label): void {
        console.log("TEST PASS: " + label);
        step++;
        elapsed = 0;
    }
    function check(ok, label): bool {
        if (ok) return true;
        if (elapsed > 5000) {
            console.error("TEST FAIL: " + label + "; configured mode=" + control.themeConfiguredMode
                + "; current=" + control.wallpaperCurrent + "; busy=" + control.wallpaperBusy
                + "; models=" + JSON.stringify(control.wallpapers));
            Qt.quit();
        }
        return false;
    }

    Timer {
        running: true
        repeat: true
        interval: 50
        onTriggered: {
            test.elapsed += interval;
            switch (test.step) {
            case 0:
                if (!test.check(control.available, "Noctalia executable discovered")) return;
                control.refreshStatus();
                test.pass("Noctalia executable discovered");
                break;
            case 1:
                if (!test.check(control.themeAvailable && control.themeConfiguredMode === "dark", "theme state")) return;
                if (!test.check(!control.setTheme("invalid"), "theme allowlist")) return;
                if (!test.check(control.setTheme("auto"), "set auto theme")) return;
                test.pass("theme status and allowed set");
                break;
            case 2:
                if (!test.check(control.themeConfiguredMode === "auto", "configured theme readback")) return;
                control.refreshWallpapers();
                test.pass("theme readback");
                break;
            case 3:
                if (!test.check(control.wallpaperAvailable && !control.wallpaperBusy
                    && control.wallpapers.length === 6, "configured directory preview")) return;
                if (!test.check(control.wallpapers.every(w => !w.name.includes("escape") && !w.name.includes("private"))
                    && control.wallpapers.some(w => w.url.includes("%23") && w.url.includes("%20")),
                    "no symlink or recursive read and encoded filenames")) return;
                if (!test.check(!control.applyWallpaper("/missing/outside.png"), "unlisted path blocked")) return;
                const first = control.wallpapers.find(w => w.name === "01 first#file.png");
                if (!test.check(first && control.applyWallpaper(first.path), "selected file apply")) return;
                test.wanted = first.path;
                test.pass("configured local wallpaper preview and selected apply");
                break;
            case 4:
                if (!test.check(!control.wallpaperBusy && control.wallpaperCurrent === test.wanted,
                    "wallpaper actual readback")) return;
                fixture.command = ["sh", "-c", "for i in $(seq 10 65); do touch \"$1/wallpapers/extra-$i.png\"; done",
                    "wallpaper-fixture", Quickshell.env("ISLAND_FIXTURE_SETTINGS_DIR")];
                fixture.running = true;
                test.pass("wallpaper actual readback");
                break;
            case 5:
                if (fixture.running) return;
                control.refreshWallpapers();
                test.pass("large directory fixture ready");
                break;
            case 6:
                if (!test.check(!control.wallpaperBusy && control.wallpapers.length === 40,
                    "preview capped at forty paths")) return;
                fixture.command = ["sh", "-c", "ln -s \"$1/outside\" \"$1/wallpapers-symlink\"; printf '%s\\n' \"$1/wallpapers-symlink\" > \"$1/wallpaper-dir\"",
                    "wallpaper-fixture", Quickshell.env("ISLAND_FIXTURE_SETTINGS_DIR")];
                fixture.running = true;
                test.pass("preview directory cap enforced");
                break;
            case 7:
                if (fixture.running) return;
                control.refreshWallpapers();
                test.pass("symlink directory fixture ready");
                break;
            case 8:
                if (!test.check(!control.wallpaperBusy && control.wallpapers.length === 1
                    && control.wallpapers[0].path === test.wanted, "configured symlink directory refused")) return;
                if (!test.check(!control.sessionAction("reboot", false)
                    && !control.sessionAction("logout", false)
                    && !control.sessionAction("powerOff", false)
                    && !control.sessionAction("suspend", false)
                    && !control.sessionAction("invalid", true), "session explicit confirmation/allowlist")) return;
                if (!test.check(control.sessionAction("suspend", true), "confirmed fixture session action")) return;
                test.pass("symlink rejected and unconfirmed session actions blocked");
                break;
            case 9:
                if (control.sessionBusy || test.elapsed < 300) return;
                test.pass("confirmed session action logged by fake command only");
                console.log("TEST APPEARANCE COMPLETE");
                Qt.quit();
                break;
            }
        }
    }
}
