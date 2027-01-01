import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    property string outputName: ""
    property string device: ""
    property string connector: ""
    property real level: 0
    property int pending: -1
    property bool hasBrightnessctl: false
    property bool hasNoctalia: false
    property bool hasUdevadm: false
    property bool refreshPending: false
    property bool initialized: false
    readonly property bool available: device.length > 0 && (!connector || connector === outputName)
        && (hasBrightnessctl || (hasNoctalia && outputName.length > 0))
    signal changed(real value)

    function refresh(): void {
        if (reader.running) refreshPending = true;
        else reader.running = true;
    }

    function setLevel(value: real): void {
        if (!available) return;
        pending = Math.max(1, Math.min(100, Math.round(value * 100)));
        writes.restart();
    }

    Component.onCompleted: {
        initialized = true;
        refresh();
    }
    onOutputNameChanged: { if (initialized) refresh(); }
    Process {
        id: reader
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do "
            + "[ -r \"$d/brightness\" ] || continue; "
            + "parent=$(basename \"$(dirname \"$(readlink -f \"$d\")\")\"); "
            + "case $parent in card[0-9]*-*) output=${parent#*-};; *) output=-;; esac; "
            + "printf '%s %s %s %s\\n' \"${d##*/}\" \"$(cat \"$d/brightness\")\" \"$(cat \"$d/max_brightness\")\" \"$output\"; break; done; "
            + "if command -v brightnessctl >/dev/null; then printf 'brightnessctl\\n'; fi; "
            + "if command -v noctalia-kwe >/dev/null; then printf 'noctalia-kwe\\n'; fi; "
            + "if command -v udevadm >/dev/null; then printf 'udevadm\\n'; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = /^([a-zA-Z0-9_.:-]+) (\d+) (\d+) ([a-zA-Z0-9_.:-]+)$/m.exec(text);
                const previous = service.available;
                service.connector = match && match[4] !== "-" ? match[4] : "";
                service.device = match && Number(match[3]) > 0 ? match[1] : "";
                service.hasBrightnessctl = /^brightnessctl$/m.test(text);
                service.hasNoctalia = /^noctalia-kwe$/m.test(text);
                service.hasUdevadm = /^udevadm$/m.test(text);
                // No kernel backlight monitor without a real device.
                if (service.device.length && service.hasUdevadm) {
                    if (!events.running && !reconnect.running) events.running = true;
                } else {
                    reconnect.stop();
                    if (events.running) events.running = false;
                }
                if (!service.available) return;
                const value = Number(match[2]) / Number(match[3]);
                if (previous && Math.abs(value - service.level) >= 0.004) service.changed(value);
                service.level = value;
            }
        }
        onExited: {
            if (service.refreshPending) {
                service.refreshPending = false;
                reads.restart();
            }
        }
    }

    Process {
        id: events
        command: ["udevadm", "monitor", "--kernel", "--subsystem-match=backlight"]
        stdout: SplitParser {
            onRead: line => { if (line.includes("(backlight)")) reads.restart(); }
        }
        onExited: { if (service.device.length && service.hasUdevadm) reconnect.restart(); }
    }

    Timer {
        id: reconnect
        interval: 4000
        onTriggered: {
            service.refresh();
            if (service.device.length && service.hasUdevadm) events.running = true;
        }
    }
    Timer {
        id: reads
        interval: 60
        onTriggered: service.refresh()
    }
    Timer {
        id: writes
        interval: 50
        onTriggered: {
            if (writer.running || service.pending < 0 || !service.available) return;
            const value = service.pending;
            service.pending = -1;
            writer.command = service.hasBrightnessctl
                ? ["brightnessctl", "-d", service.device, "set", value + "%"]
                : ["noctalia-kwe", "msg", "brightness-set", service.outputName, String(value)];
            writer.running = true;
        }
    }
    Process {
        id: writer
        onExited: code => {
            if (code !== 0) console.warn("Island: could not set display brightness");
            reads.restart();
            if (service.pending >= 0) writes.restart();
        }
    }
}
