import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    // Worker verifies safe Noctalia version; never owns notification bus.
    property bool enabled: true
    property bool available: false
    property bool safeToShow: false
    property int retryDelay: 5000
    property real activePreviewId: 0
    signal arrived(string app, string title, string body, string desktopEntry, string verifiedIcon)
    signal unsafe()
    signal previewClosed()

    function clearLease(): void {
        const hadPreview = activePreviewId > 0;
        activePreviewId = 0;
        lease.stop();
        if (hadPreview) previewClosed();
    }

    function validId(value): bool {
        return typeof value === "number" && Number.isInteger(value) && value > 0 && value <= 4294967295;
    }

    function bounded(value, limit: int): bool {
        return typeof value === "string" && value.length <= limit * 2 && Array.from(value).length <= limit
            && !/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/.test(value);
    }
    function desktopToken(value): string {
        return typeof value === "string" && /^[A-Za-z0-9][A-Za-z0-9._+-]{0,119}$/.test(value)
            && !value.includes("..") ? value : "";
    }

    function invalidate(knownAvailable: bool): void {
        const wasSafe = safeToShow;
        available = knownAvailable;
        safeToShow = false;
        clearLease();
        if (wasSafe) unsafe();
    }

    function acceptPacket(line: string): void {
        if (!enabled) return;
        if (line.length > 8192) { invalidate(false); return; }
        let packet;
        try { packet = JSON.parse(line); } catch (_) { invalidate(false); return; }
        if (!packet || typeof packet.available !== "boolean" || typeof packet.safeToShow !== "boolean"
            || !Array.isArray(packet.arrivals) || packet.arrivals.length > 5
            || (packet.clearPreview !== undefined && typeof packet.clearPreview !== "boolean")
            || (packet.activePreview !== undefined && packet.activePreview !== null && !validId(packet.activePreview))) {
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
        const replacement = packet.arrivals.length === 1 && validId(packet.arrivals[0]?.id)
            && packet.arrivals[0].id === packet.activePreview;
        if (!replacement && (packet.clearPreview === true || (packet.activePreview === null && activePreviewId > 0)))
            clearLease();
        if (packet.activePreview !== undefined && packet.activePreview !== null) {
            if (packet.activePreview === activePreviewId) lease.restart();
            else if (!packet.arrivals.some(entry => entry && entry.id === packet.activePreview)) {
                clearLease(); return;
            }
        }
        for (const entry of packet.arrivals) {
            if (!entry || !bounded(entry.app, 48)) {
                invalidate(false); return;
            }
            const app = entry.app.replace(/[<>]/g, "").trim();
            let title = "", body = "", desktop = "", icon = "";
            if (entry.id !== undefined) {
                if (!validId(entry.id) || entry.id !== packet.activePreview || packet.arrivals.length !== 1) {
                    invalidate(false); return;
                }
                activePreviewId = entry.id;
                lease.restart();
                desktop = desktopToken(entry.desktopEntry);
                if (typeof entry.verifiedIcon === "string" && entry.verifiedIcon.length <= 512
                    && entry.verifiedIcon.startsWith("/") && !/[\x00-\x1f\x7f:]/.test(entry.verifiedIcon)
                    && !entry.verifiedIcon.includes(".."))
                    icon = entry.verifiedIcon;
                if (bounded(entry.title, 80) && bounded(entry.body, 180)) {
                    title = entry.title;
                    body = entry.body;
                }
            } else {
                // Legacy/app-only packets never carry rich text.
                clearLease();
            }
            arrived(app, title, body, desktop, icon);
        }
    }

    Timer {
        id: lease
        interval: 3200
        onTriggered: service.clearLease()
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
}
