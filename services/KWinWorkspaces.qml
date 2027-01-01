import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    readonly property string busName: "org.kde.KWin"
    readonly property string objectPath: "/VirtualDesktopManager"
    readonly property string iface: "org.kde.KWin.VirtualDesktopManager"
    readonly property var busArgs: ["busctl", "--user", "--timeout=2s", "--auto-start=no"]
    property var desktops: []
    property string current: ""
    readonly property bool available: desktops.length > 0 && current.length > 0
    property bool refreshPending: false
    property string requestedDesktop: ""
    property int ownerEpoch: 0
    property int retryDelay: 2000

    function refresh(): void {
        if (snapshot.running) refreshPending = true;
        else {
            snapshot.epoch = ownerEpoch;
            snapshot.running = true;
        }
    }

    function clear(): void {
        if (desktops.length) desktops = [];
        if (current.length) current = "";
        requestedDesktop = "";
    }

    function acceptSnapshot(text: string): void {
        if (snapshot.epoch !== ownerEpoch) return;
        try {
            const payload = JSON.parse(text).data[0];
            const rows = payload.desktops.data;
            const active = payload.current.data;
            if (!Array.isArray(rows) || !rows.length || typeof active !== "string" || !active)
                throw new Error("missing desktop properties");
            const uuids = new Set(), indices = new Set();
            const next = rows.map(row => {
                if (!Array.isArray(row) || row.length !== 3 || !Number.isInteger(row[0]) || row[0] < 0
                    || typeof row[1] !== "string" || !row[1] || /[\x00-\x1f\x7f]/.test(row[1])
                    || typeof row[2] !== "string" || uuids.has(row[1]) || indices.has(row[0]))
                    throw new Error("invalid desktop row");
                uuids.add(row[1]);
                indices.add(row[0]);
                return { index: row[0], uuid: row[1], name: row[2] };
            });
            if (!uuids.has(active)) throw new Error("active desktop missing");
            next.sort((a, b) => a.index - b.index);
            // Preserve delegates when only the active desktop changes.
            if (next.length !== desktops.length || next.some((desktop, i) =>
                desktop.uuid !== desktops[i].uuid || desktop.name !== desktops[i].name
                || desktop.index !== desktops[i].index))
                desktops = next;
            current = active;
        } catch (_) {
            service.clear();
            console.warn("Island: invalid KWin virtual desktop response");
        }
    }

    function switchTo(uuid: string): bool {
        if (!available || !desktops.some(desktop => desktop.uuid === uuid)) return false;
        // Keep newest intent while prior Set may still be in flight.
        requestedDesktop = uuid;
        sendDesktopRequest();
        return true;
    }

    function sendDesktopRequest(): void {
        if (!requestedDesktop || setDesktop.running) return;
        const uuid = requestedDesktop;
        requestedDesktop = "";
        if (!available || !desktops.some(desktop => desktop.uuid === uuid)) return;
        setDesktop.command = busArgs.concat(["set-property", busName, objectPath, iface,
            "current", "s", uuid]);
        setDesktop.running = true;
    }

    Process {
        id: events
        running: true
        // Watch ownership for restart recovery without CLI polling.
        command: ["busctl", "--user", "--json=short", "monitor",
            "--match=type='signal',sender='" + service.busName + "',path='" + service.objectPath
                + "',interface='" + service.iface + "'",
            "--match=type='signal',sender='org.freedesktop.DBus',interface='org.freedesktop.DBus'"
                + ",member='NameOwnerChanged',arg0='" + service.busName + "'",
            "--match=type='signal',sender='" + service.busName + "',path='" + service.objectPath
                + "',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'"]
        stdout: SplitParser {
            onRead: line => {
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.member === "NameOwnerChanged") {
                    service.ownerEpoch += 1;
                    service.clear();
                    coalesce.restart();
                } else if (["currentChanged", "desktopCreated", "desktopRemoved", "desktopDataChanged",
                    "countChanged", "PropertiesChanged"].includes(event.member))
                    coalesce.restart();
            }
        }
        onStarted: {
            // Subscription registration can lag process creation by a few ms.
            initialRead.restart();
        }
        onExited: {
            initialRead.stop();
            service.ownerEpoch += 1;
            service.clear();
            reconnect.restart();
            service.retryDelay = Math.min(30000, service.retryDelay * 2);
        }
    }

    Timer {
        id: initialRead
        interval: 120
        onTriggered: service.refresh()
    }

    Timer {
        id: reconnect
        interval: service.retryDelay
        onTriggered: events.running = true
    }

    Timer {
        id: coalesce
        interval: 25
        onTriggered: service.refresh()
    }

    Process {
        id: snapshot
        property int epoch: 0
        command: service.busArgs.concat(["--json=short", "call", service.busName, service.objectPath,
            "org.freedesktop.DBus.Properties", "GetAll", "s", service.iface])
        stdout: StdioCollector { id: snapshotOutput }
        onExited: code => {
            if (code === 0) {
                service.acceptSnapshot(snapshotOutput.text);
                service.retryDelay = 2000;
            }
            else if (snapshot.epoch === service.ownerEpoch) service.clear();
            if (service.refreshPending) {
                service.refreshPending = false;
                coalesce.restart();
            }
        }
    }

    Process {
        id: setDesktop
        onExited: code => {
            if (code !== 0) console.warn("Island: KWin did not confirm the workspace change");
            coalesce.restart();
            Qt.callLater(service.sendDesktopRequest);
        }
    }
}
