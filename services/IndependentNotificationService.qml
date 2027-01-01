import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    required property bool previewEnabled
    property bool available: false
    property bool safeToShow: false
    property bool dnd: false
    property int dndEpoch: 0
    property var history: []
    property bool historyOpen: false
    readonly property var receiverPid: worker.running ? worker.processId : null
    readonly property int generation: Math.floor(Math.random() * 2147483646) + 1
    property real lastSequence: 0
    property real previewId: 0
    property int previewEpoch: 1
    property int historyEpoch: 0
    property var receiverCounts: ({notifyAccepted: 0, notifyRejected: 0, previewEligible: 0, previewEmitted: 0,
        rejectedSize: 0, rejectedUnavailable: 0, rejectedInvalid: 0, rejectedInternal: 0})
    property real qmlReceived: 0
    property real qmlShown: 0
    readonly property var diagnostics: ({
        notifyAccepted: receiverCounts.notifyAccepted,
        notifyRejected: receiverCounts.notifyRejected,
        previewEligible: receiverCounts.previewEligible,
        previewEmitted: receiverCounts.previewEmitted,
        rejectedSize: receiverCounts.rejectedSize, rejectedUnavailable: receiverCounts.rejectedUnavailable,
        rejectedInvalid: receiverCounts.rejectedInvalid, rejectedInternal: receiverCounts.rejectedInternal,
        qmlReceived: qmlReceived,
        qmlShown: qmlShown
    })
    signal arrived(string app, string title, string body, string desktopEntry, string verifiedIcon)
    signal unsafe()
    signal previewClosed()

    function acceptCounts(value): void {
        // Optional metadata: ignore missing/malformed/regressing counters, never change gates.
        const keys = ["notifyAccepted", "notifyRejected", "previewEligible", "previewEmitted",
            "rejectedSize", "rejectedUnavailable", "rejectedInvalid", "rejectedInternal"];
        if (!value || !keys.every(k => Number.isSafeInteger(value[k]) && value[k] >= receiverCounts[k])
            || value.previewEmitted > value.previewEligible || value.previewEligible > value.notifyAccepted
            || Math.min(Number.MAX_SAFE_INTEGER, value.rejectedSize + value.rejectedUnavailable
                + value.rejectedInvalid + value.rejectedInternal) !== value.notifyRejected) return;
        receiverCounts = {
            notifyAccepted: value.notifyAccepted, notifyRejected: value.notifyRejected,
            previewEligible: value.previewEligible, previewEmitted: value.previewEmitted,
            rejectedSize: value.rejectedSize, rejectedUnavailable: value.rejectedUnavailable,
            rejectedInvalid: value.rejectedInvalid, rejectedInternal: value.rejectedInternal
        };
    }
    function noteOfferResult(shown: bool): void {
        if (shown && qmlShown < qmlReceived) qmlShown++;
    }

    function validId(id): bool {
        return typeof id === "number" && Number.isInteger(id) && id > 0 && id <= 4294967295;
    }
    function bounded(value, limit: int): bool {
        return typeof value === "string" && value.length <= limit * 2 && Array.from(value).length <= limit
            && !/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/.test(value);
    }
    function desktopToken(value): string {
        return typeof value === "string" && /^[A-Za-z0-9][A-Za-z0-9._+-]{0,119}$/.test(value)
            && !value.includes("..") ? value : "";
    }
    function clearPreview(): void {
        if (previewId > 0) { previewId = 0; previewClosed(); }
    }
    function invalidate(knownAvailable: bool): void {
        historyRefresh.stop();
        available = knownAvailable;
        safeToShow = false;
        history = [];
        clearPreview();
        unsafe();
    }
    function send(command): void {
        if (!worker.running) return;
        command.generation = generation;
        command.dndEpoch = dndEpoch;
        worker.write(JSON.stringify(command) + "\n");
    }
    function setDnd(enabled: bool): void {
        if (!available || enabled === dnd) return;
        if (dndEpoch >= 2147483647) { invalidate(false); return; }
        dndEpoch++;
        dnd = enabled;
        invalidate(true);
        send({op: "dnd", enabled: enabled, dndEpoch: dndEpoch});
    }
    function refreshHistory(): void {
        if (historyOpen && available && safeToShow && !historyRefresh.running) {
            historyEpoch = historyEpoch >= 2147483647 ? 1 : historyEpoch + 1;
            historyRefresh.start();
        }
    }
    function setHistoryOpen(open: bool): void {
        if (historyOpen === open) { if (open) refreshHistory(); return; }
        historyOpen = open;
        if (open) refreshHistory();
        else { historyRefresh.stop(); history = []; }
    }
    function dismiss(id, revision): void {
        if (safeToShow && validId(id) && validId(revision)) { send({op: "dismiss", id: id, revision: revision}); refreshHistory(); }
    }
    function invoke(id, revision, key: string): void {
        if (safeToShow && validId(id) && validId(revision) && bounded(key, 128)) { send({op: "invoke", id: id, revision: revision, key: key}); refreshHistory(); }
    }
    function clearHistory(): void {
        if (safeToShow) { history = []; send({op: "clear"}); refreshHistory(); }
    }
    function cleanEntry(entry, isHistory: bool) {
        if (!entry || !validId(entry.id) || !validId(entry.revision) || !bounded(entry.app, 48) || !bounded(entry.title, 80) || !bounded(entry.body, 180))
            return null;
        const result = { id: entry.id, revision: entry.revision, app: entry.app, title: entry.title,
            body: entry.body, desktopEntry: desktopToken(entry.desktopEntry), verifiedIcon: "" };
        if (typeof entry.verifiedIcon === "string" && entry.verifiedIcon.length <= 512
            && entry.verifiedIcon.startsWith("/") && !/[\x00-\x1f\x7f:]/.test(entry.verifiedIcon)
            && !entry.verifiedIcon.includes("..")) result.verifiedIcon = entry.verifiedIcon;
        if (!isHistory) return result;
        if (typeof entry.active !== "boolean" || !Array.isArray(entry.actions) || entry.actions.length > 8) return null;
        let actions = [];
        for (const action of entry.actions) {
            if (!action || !bounded(action.key, 128) || !bounded(action.label, 60)) return null;
            actions.push({key: action.key, label: action.label});
        }
        result.active = entry.active;
        result.actions = actions;
        return result;
    }
    function acceptPacket(line: string): void {
        if (line.length > 262144) { invalidate(false); return; }
        let packet;
        try { packet = JSON.parse(line); } catch (_) { invalidate(false); return; }
        if (!packet || packet.generation !== generation || !Number.isSafeInteger(packet.sequence)
            || packet.sequence <= lastSequence) return;
        lastSequence = packet.sequence;
        if (!Number.isInteger(packet.dndEpoch) || packet.dndEpoch < 0 || packet.dndEpoch > 2147483647) {
            invalidate(false); return;
        }
        if (packet.dndEpoch < dndEpoch) return;
        if (packet.dndEpoch > dndEpoch) { invalidate(false); return; }
        if (packet.type === "status") {
            if (typeof packet.available !== "boolean" || typeof packet.safeToShow !== "boolean" || typeof packet.dnd !== "boolean") {
                invalidate(false); return;
            }
            if (packet.dnd !== dnd) { invalidate(false); return; }
            acceptCounts(packet.counts);
            watchdog.restart();
            const wasSafe = safeToShow;
            if (!packet.available || !packet.safeToShow || dnd) { invalidate(packet.available); return; }
            available = true;
            safeToShow = true;
            if (!wasSafe) refreshHistory();
            return;
        }
        if (!available || !safeToShow) return;
        if (packet.type === "preview") {
            const entry = cleanEntry(packet, false);
            if (!entry) { invalidate(false); return; }
            if (previewEnabled && packet.previewEpoch === previewEpoch) {
                previewId = entry.id;
                qmlReceived = Math.min(qmlReceived + 1, Number.MAX_SAFE_INTEGER);
                arrived(entry.app, entry.title, entry.body, entry.desktopEntry, entry.verifiedIcon);
            }
        } else if (packet.type === "close") {
            if (!validId(packet.id)) { invalidate(false); return; }
            if (packet.id === previewId) clearPreview();
        } else if (packet.type === "historyChanged") {
            refreshHistory();
        } else if (packet.type === "history") {
            if (!historyOpen || packet.historyEpoch !== historyEpoch) return;
            if (!Array.isArray(packet.entries) || packet.entries.length > 30) { invalidate(false); return; }
            let result = [], seen = {};
            for (const row of packet.entries) {
                const entry = cleanEntry(row, true);
                if (!entry || seen[entry.id]) { invalidate(false); return; }
                seen[entry.id] = true;
                result.push(entry);
            }
            history = result;
        } else invalidate(false);
    }
    onPreviewEnabledChanged: {
        previewEpoch = previewEpoch >= 2147483647 ? 1 : previewEpoch + 1;
        if (!previewEnabled) clearPreview();
        send({op: "preview", enabled: previewEnabled, previewEpoch: previewEpoch});
    }
    Timer {
        id: historyRefresh
        interval: 100
        onTriggered: {
            if (service.historyOpen && service.available && service.safeToShow)
                service.send({op: "history", historyEpoch: service.historyEpoch});
        }
    }
    Timer { id: watchdog; interval: 3500; onTriggered: service.invalidate(false) }
    Process {
        id: worker
        stdinEnabled: true
        command: ["/usr/bin/python3", decodeURIComponent(String(Qt.resolvedUrl("independent_notification_server.py")).replace(/^file:\/\//, "")), String(service.generation)]
        running: true
        stdout: SplitParser { onRead: line => service.acceptPacket(line) }
        stderr: SplitParser { onRead: _line => {} }
        onStarted: service.send({op: "preview", enabled: service.previewEnabled, previewEpoch: service.previewEpoch})
        onExited: { watchdog.stop(); service.invalidate(false); }
    }
}
