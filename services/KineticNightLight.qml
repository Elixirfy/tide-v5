import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    readonly property var args: ["busctl", "--user", "--timeout=2s", "--auto-start=no"]
    property bool capable: false
    property bool configured: false
    property bool running: false
    property int temperature: 6500
    property string shortcutPath: ""
    property string shortcutSignature: ""
    readonly property bool available: capable && configured && shortcutPath.length > 0 && shortcutSignature.length > 0

    function refresh(): void {
        if (!reader.running) reader.running = true;
        if (!shortcutProbe.running && !shortcutPath) shortcutProbe.running = true;
    }

    function toggle(): void {
        if (!available || toggleProcess.running) return;
        const command = args.concat(["call", "org.kde.kglobalaccel", shortcutPath,
            "org.kde.kglobalaccel.Component", "invokeShortcut", shortcutSignature, "Toggle Night Color"]);
        if (shortcutSignature === "ss") command.push("default");
        toggleProcess.command = command;
        toggleProcess.running = true;
    }

    function parseStatus(text: string): void {
        try {
            const properties = JSON.parse(text).data[0];
            capable = properties.available?.data === true;
            configured = properties.enabled?.data === true;
            running = properties.running?.data === true;
            temperature = Number(properties.currentTemperature?.data || 6500);
        } catch (_) {
            capable = false;
            configured = false;
            running = false;
            temperature = 6500;
        }
    }

    Process {
        id: reader
        command: service.args.concat(["--json=short", "call", "org.kde.KWin.NightLight",
            "/org/kde/KWin/NightLight", "org.freedesktop.DBus.Properties", "GetAll", "s", "org.kde.KWin.NightLight"])
        stdout: StdioCollector {
            onStreamFinished: service.parseStatus(text)
        }
        onExited: code => {
            if (code !== 0) {
                service.capable = false;
                service.configured = false;
                service.running = false;
                service.shortcutPath = "";
                service.shortcutSignature = "";
            }
        }
    }

    Process {
        id: shortcutProbe
        // KineticWE registers "Toggle Night Color" on component "kineticwe".
        // Discover the actual registered action and method signature before
        // offering it. Stock KWin's component id is "kwin".
        command: ["sh", "-c", "for p in /component/kineticwe /component/kwin; do "
            + "names=$(busctl --user --timeout=2s --auto-start=no --json=short call org.kde.kglobalaccel \"$p\" org.kde.kglobalaccel.Component shortcutNames s default 2>/dev/null) || "
            + "names=$(busctl --user --timeout=2s --auto-start=no --json=short call org.kde.kglobalaccel \"$p\" org.kde.kglobalaccel.Component shortcutNames 2>/dev/null) || continue; "
            + "case \"$names\" in *'\"Toggle Night Color\"'*) ;; *) continue;; esac; "
            + "sig=$(busctl --user --timeout=2s --no-pager --no-legend introspect org.kde.kglobalaccel \"$p\" org.kde.kglobalaccel.Component 2>/dev/null "
            + "| awk '$1 == \".invokeShortcut\" && $2 == \"method\" && ($3 == \"s\" || $3 == \"ss\") {print $3; exit}'); "
            + "case \"$sig\" in s|ss) printf '%s %s\\n' \"$p\" \"$sig\"; break;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = /^(\/component\/(?:kineticwe|kwin)) (s|ss)$/.exec(text.trim());
                service.shortcutPath = match ? match[1] : "";
                service.shortcutSignature = match ? match[2] : "";
            }
        }
    }

    Process {
        id: toggleProcess
        onExited: code => {
            if (code !== 0) {
                console.warn("Island: KWin did not accept the Night Light action");
                service.shortcutPath = "";
                service.shortcutSignature = "";
            }
            // Re-read compositor state; other apps can inhibit Night Light.
            settle.restart();
        }
    }
    Timer { id: settle; interval: 200; onTriggered: service.refresh() }
}
