// Real QML offscreen harness; only fake external busctl/Noctalia commands.
//@ pragma AppId local.dynamic-island.backend-test
import QtQuick
import Quickshell
import Quickshell.Io
import "services"
import "components/Calculator.js" as Calculator

ShellRoot {
    id: test
    property int step: 0
    property int elapsed: 0
    property var initialModel: null
    property var openedPanels: []
    property var failedPanels: []
    property bool screenshotRequested: false

    KWinWorkspaces { id: workspaces }
    BrightnessService { id: brightness; outputName: "test-screen" }
    MediaService { id: media }
    BatteryService { id: battery }
    NetworkService { id: network }
    AudioService { id: audio }
    NoctaliaBridge {
        id: noctalia
        outputName: "TEST-1"
        onOpened: panel => test.openedPanels.push(panel)
        onFailed: panel => test.failedPanels.push(panel)
        onScreenshotRequested: test.screenshotRequested = true
    }
    Process { id: external }

    function externalChange(args): void {
        external.command = ["busctl"].concat(args);
        external.running = true;
    }
    function pass(label): void {
        console.log("TEST PASS: " + label);
        step++;
        elapsed = 0;
    }
    function check(ok, label): bool {
        if (ok) return true;
        if (elapsed > 2400) {
            console.error("TEST FAIL: " + label + " desktops=" + JSON.stringify(workspaces.desktops)
                + " current=" + workspaces.current + " opened=" + JSON.stringify(openedPanels)
                + " failed=" + JSON.stringify(failedPanels));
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
                if (Quickshell.env("ISLAND_TEST_NO_BACKLIGHT") === "1"
                    && !test.check(!brightness.available, "brightness disabled without hardware")) return;
                if (!test.check(!media.available && !media.progressSupported && media.progress === 0,
                    "no player progress state")) return;
                media.refreshProgress();
                if (!test.check(Calculator.calculate("2^3^2 + sqrt(4)").value === "514"
                    && Calculator.calculate("0.1+0.2").value === "0.3"
                    && !Calculator.calculate("1/0").ok && !Calculator.calculate("alert(1)").ok,
                    "safe calculator through real QML engine")) return;
                if (!test.check(!battery.available && battery.percent === 0, "no system battery state")) return;
                if (!test.check(!network.available && !network.wifiAvailable && !network.connected, "no NetworkManager state")) return;
                if (!test.check(!audio.available && audio.deviceName === "", "no PipeWire device name")) return;
                if (!test.check(workspaces.available && workspaces.desktops.length === 3
                    && workspaces.current === "desk-1", "initial empty desktops are present")) return;
                test.initialModel = workspaces.desktops;
                test.externalChange(["--fixture-current", "desk-3"]);
                test.pass("initial empty desktops are present");
                break;
            case 1:
                if (!test.check(workspaces.current === "desk-3", "external desktop switch")) return;
                if (!test.check(test.initialModel === workspaces.desktops, "stable repeater model when active changes")) return;
                workspaces.switchTo("desk-2");
                test.pass("external switch preserves delegate identity");
                break;
            case 2:
                if (!test.check(workspaces.current === "desk-2", "click switches to empty desktop")) return;
                workspaces.switchTo("desk-1");
                workspaces.switchTo("desk-2");
                test.pass("click switches to empty desktop");
                break;
            case 3:
                if (test.elapsed < 450) return;
                if (!test.check(workspaces.current === "desk-2", "latest rapid click wins")) return;
                test.externalChange(["--fixture-rename", "Writing"]);
                test.pass("latest rapid click wins");
                break;
            case 4:
                if (!test.check(workspaces.desktops[1]?.name === "Writing", "desktop rename")) return;
                test.externalChange(["--fixture-add"]);
                test.pass("desktop rename");
                break;
            case 5:
                if (!test.check(workspaces.desktops.length === 4, "desktop add")) return;
                test.externalChange(["--fixture-remove"]);
                test.pass("desktop add");
                break;
            case 6:
                if (!test.check(workspaces.desktops.length === 3, "desktop remove")) return;
                test.externalChange(["--fixture-owner", "no"]);
                test.pass("desktop remove");
                break;
            case 7:
                if (!test.check(!workspaces.available && workspaces.desktops.length === 0, "compositor disappearance clears stale state")) return;
                test.externalChange(["--fixture-owner", "yes"]);
                test.pass("compositor disappearance clears stale state");
                break;
            case 8:
                if (!test.check(workspaces.available && workspaces.desktops.length === 3, "compositor recovery")) return;
                noctalia.open("wallhaven");
                noctalia.open("wallhaven");
                test.pass("compositor recovery");
                break;
            case 9:
                if (test.elapsed < 400) return;
                if (!test.check(test.openedPanels.length === 1 && test.openedPanels[0] === "wallhaven", "Wallhaven single handoff")) return;
                noctalia.open("wallpaper");
                noctalia.open("clipboard");
                noctalia.open("wallpaper");
                test.pass("Wallhaven single handoff");
                break;
            case 10:
                if (test.elapsed < 400) return;
                if (!test.check(test.openedPanels.length === 2 && test.openedPanels[1] === "wallpaper", "Noctalia latest intent")) return;
                noctalia.open("notifications");
                test.pass("Noctalia latest intent");
                break;
            case 11:
                if (!test.check(test.openedPanels.length === 3 && test.openedPanels[2] === "notifications", "notifications handoff")) return;
                noctalia.open("bogus");
                noctalia.timerFinished();
                test.pass("notifications handoff");
                break;
            case 12:
                if (test.elapsed < 400) return;
                if (!test.check(test.failedPanels.length === 1 && test.failedPanels[0] === "bogus", "unknown action rejected")) return;
                noctalia.open("settings");
                test.pass("unknown action rejected");
                break;
            case 13:
                if (!test.check(test.openedPanels.length === 4 && test.openedPanels[3] === "settings", "settings handoff")) return;
                noctalia.open("calculator");
                test.pass("settings handoff");
                break;
            case 14:
                if (!test.check(test.openedPanels.length === 5 && test.openedPanels[4] === "calculator", "calculator handoff")) return;
                noctalia.open("network");
                test.pass("calculator handoff");
                break;
            case 15:
                if (!test.check(test.openedPanels.length === 6 && test.openedPanels[5] === "network", "network handoff")) return;
                noctalia.refreshStatus();
                test.pass("network handoff");
                break;
            case 16:
                if (!test.check(noctalia.dndAvailable && !noctalia.dndEnabled && noctalia.themeMode === "dark"
                    && noctalia.nightLightAvailable && noctalia.nightLightEnabled, "actual status read from command fixtures")) return;
                noctalia.toggleDnd();
                noctalia.toggleTheme();
                noctalia.toggleNightLight();
                test.pass("DND/theme/Night Light status confirmed before enabling");
                break;
            case 17:
                if (!test.check(noctalia.dndEnabled && noctalia.themeMode === "light" && !noctalia.nightLightEnabled
                    && noctalia.nightLightTemperature === 6500, "action state refreshed from fixtures")) return;
                noctalia.open("screenshot");
                test.pass("DND/theme/Night Light toggles refresh actual state");
                break;
            case 18:
                if (!test.check(test.screenshotRequested, "interactive screenshot handoff")) return;
                if (test.elapsed < 300) return;
                test.pass("interactive screenshot handoff");
                console.log("TEST BACKEND COMPLETE");
                Qt.quit();
                break;
            }
        }
    }
}
