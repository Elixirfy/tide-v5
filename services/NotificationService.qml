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
    property real lastArrivalId: 0
    property int workerGeneration: 0
    property real lastSequence: 0
    property bool baselineReady: false
    property bool restartAfterStop: false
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
        baselineReady = false;
        lastArrivalId = 0;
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
        if (!packet || !Number.isInteger(packet.generation) || packet.generation <= 0
            || !Number.isSafeInteger(packet.sequence) || packet.sequence <= 0) {
            invalidate(false);
            return;
        }
        // Reject queued packets from a stopped helper and replay/out-of-order delivery.
        if (packet.generation !== workerGeneration || packet.sequence <= lastSequence) return;
        lastSequence = packet.sequence;
        if (typeof packet.available !== "boolean" || typeof packet.safeToShow !== "boolean"
            || typeof packet.baselineReady !== "boolean"
            || !Array.isArray(packet.arrivals) || packet.arrivals.length > 5
            || typeof packet.clearPreview !== "boolean"
            || (packet.activePreview !== null && !validId(packet.activePreview))) {
            invalidate(false);
            return;
        }
        if (!packet.available || !packet.safeToShow || !packet.baselineReady) {
            invalidate(packet.available);
            return;
        }
        if (!baselineReady) {
            if (packet.arrivals.length || packet.activePreview !== null) {
                invalidate(packet.available);
                return;
            }
            baselineReady = true;
        }
        available = true;
        safeToShow = true;
        retryDelay = 5000;
        const replacement = packet.arrivals.length === 1 && validId(packet.arrivals[0]?.id)
            && packet.arrivals[0].id === packet.activePreview;
        if (!replacement && (packet.clearPreview || packet.activePreview === null)) {
            clearLease();
            lastArrivalId = 0;
        }
        if (packet.activePreview !== null) {
            if (packet.activePreview === activePreviewId && packet.arrivals.length === 0) lease.restart();
            else if (packet.activePreview !== activePreviewId && !replacement) {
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
                if (lastArrivalId === entry.id) {
                    if (packet.clearPreview) invalidate(false);
                    return;
                }
                lastArrivalId = entry.id;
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
                if (packet.activePreview !== null) { invalidate(false); return; }
                // Versioned app-only packets do not carry rich text.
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

    function advanceGeneration(): void {
        workerGeneration = workerGeneration >= 2147483647 ? 1 : workerGeneration + 1;
        lastSequence = 0;
        lastArrivalId = 0;
        baselineReady = false;
    }
    function start(): void {
        if (!enabled || worker.running) return;
        advanceGeneration();
        invalidate(false);
        worker.command = ["/usr/bin/python3", decodeURIComponent(String(Qt.resolvedUrl("notification_probe.py")).replace(/^file:\/\//, "")), String(workerGeneration)];
        worker.running = true;
    }
    onEnabledChanged: {
        restart.stop();
        retryDelay = 5000;
        if (enabled) {
            restartAfterStop = worker.running;
            if (!restartAfterStop) start();
        } else {
            restartAfterStop = false;
            advanceGeneration();
            worker.running = false;
            invalidate(false);
        }
    }
    Component.onCompleted: start()

    Process {
        id: worker
        stdout: SplitParser { onRead: line => service.acceptPacket(line) }
        // Do not print raw subprocess errors or any notification data.
        stderr: SplitParser { onRead: _line => {} }
        onExited: {
            service.invalidate(false);
            if (service.enabled) {
                if (service.restartAfterStop) {
                    service.restartAfterStop = false;
                    Qt.callLater(service.start);
                } else {
                    restart.restart();
                    service.retryDelay = Math.min(30000, service.retryDelay * 2);
                }
            }
        }
    }
    Timer {
        id: restart
        interval: service.retryDelay
        onTriggered: service.start()
    }
}
