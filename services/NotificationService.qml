import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    // Worker verifies safe Noctalia version; never owns notification bus.
    property bool enabled: true
    property bool available: false
    property bool safeToShow: false
    property var recent: []
    property int retryDelay: 5000
    readonly property int maxAgeMs: 12000
    signal arrived(string app, string title, string summary)
    signal unsafe()

    function invalidate(knownAvailable: bool): void {
        const wasSafe = safeToShow;
        available = knownAvailable;
        safeToShow = false;
        recent = [];
        if (wasSafe) unsafe();
    }

    function acceptPacket(line: string): void {
        if (!enabled || line.length > 8192) return;
        let packet;
        try { packet = JSON.parse(line); } catch (_) { invalidate(false); return; }
        if (!packet || typeof packet.available !== "boolean" || typeof packet.safeToShow !== "boolean"
            || !Array.isArray(packet.arrivals)) {
            invalidate(false);
            return;
        }
        if (!packet.available || !packet.safeToShow) {
            invalidate(packet.available);
            return;
        }
        available = true;
        safeToShow = true;
        retryDelay = 5000;
        let next = recent.filter(row => Date.now() - row.timestamp <= maxAgeMs);
        for (const entry of packet.arrivals.slice(-5)) {
            // Accept only bounded app label; discard all other content.
            if (!entry || typeof entry.app !== "string" || entry.app.length > 48) continue;
            const app = entry.app.replace(/[\u0000-\u001f\u007f-\u009f<>]/g, "").trim();
            next.push({ app: app, timestamp: Date.now() });
            arrived(app, "", "");
        }
        recent = next.slice(-5);
    }

    function start(): void {
        if (!enabled || worker.running) return;
        invalidate(false);
        worker.running = true;
    }
    onEnabledChanged: {
        if (enabled) start();
        else {
            restart.stop();
            worker.running = false;
            invalidate(false);
        }
    }
    Component.onCompleted: start()

    Process {
        id: worker
        command: ["/usr/bin/python3", decodeURIComponent(String(Qt.resolvedUrl("notification_probe.py")).replace(/^file:\/\//, ""))]
        stdout: SplitParser { onRead: line => service.acceptPacket(line) }
        // Do not print raw subprocess errors or any notification data.
        stderr: SplitParser { onRead: _line => {} }
        onExited: {
            service.invalidate(false);
            if (service.enabled) {
                restart.restart();
                service.retryDelay = Math.min(30000, service.retryDelay * 2);
            }
        }
    }
    Timer {
        id: restart
        interval: service.retryDelay
        onTriggered: service.start()
    }
    Timer {
        running: service.enabled && service.recent.length > 0
        interval: 1000; repeat: true
        onTriggered: service.recent = service.recent.filter(row => Date.now() - row.timestamp <= service.maxAgeMs)
    }
}
