import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: gate
    property bool observing: false
    property string executable: ""
    readonly property bool wanted: observing && executable.startsWith("/")
    property bool watched: false
    property bool confirmed: false
    readonly property bool unlocked: wanted && watched && confirmed
    property int cycle: 0
    property int epoch: 0
    property bool queryAgain: false
    property bool monitorPending: false
    readonly property string screenSaver: "org.freedesktop.ScreenSaver"
    readonly property string screenPath: "/org/freedesktop/ScreenSaver"

    function invalidate(): void {
        epoch += 1;
        confirmed = false;
    }

    function configure(): void {
        cycle += 1;
        invalidate();
        watched = false;
        queryAgain = false;
        registrationDeadline.stop();
        if (wanted) {
            monitorPending = true;
            startMonitor();
        } else {
            monitorPending = false;
            events.running = false;
            owner.running = false;
            query.running = false;
        }
    }

    function startMonitor(): void {
        if (!wanted || events.running || !monitorPending) return;
        monitorPending = false;
        events.generation = cycle;
        events.running = true;
    }

    function readStatus(): void {
        if (!wanted || !watched) return;
        if (owner.running || query.running) {
            queryAgain = true;
            return;
        }
        queryAgain = false;
        owner.generation = epoch;
        owner.running = true;
    }

    function nativeEvent(): void {
        invalidate();
        registrationDeadline.stop();
        readStatus();
    }

    onWantedChanged: configure()
    onExecutableChanged: { if (wanted && watched) nativeEvent(); }

    Process {
        id: events
        property int generation: -1
        environment: ({ SYSTEMD_LOG_TARGET: "console", SYSTEMD_LOG_LEVEL: "info", SYSTEMD_COLORS: "0", LC_ALL: "C" })
        command: ["busctl", "--user", "--no-pager", "monitor",
            "--match=type='signal',sender='" + gate.screenSaver + "',path='" + gate.screenPath
                + "',interface='" + gate.screenSaver + "',member='ActiveChanged'",
            "--match=type='signal',sender='org.freedesktop.DBus',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='"
                + gate.screenSaver + "'"]
        stdout: SplitParser {
            onRead: line => {
                if (events.generation !== gate.cycle || !gate.watched) return;
                if (line.length > 4096) { gate.invalidate(); return; }
                if (/(?:^|\s)Interface=org\.freedesktop\.ScreenSaver\s+Member=ActiveChanged(?:\s|$)/.test(line)
                    || /(?:^|\s)Interface=org\.freedesktop\.DBus\s+Member=NameOwnerChanged(?:\s|$)/.test(line))
                    gate.nativeEvent();
            }
        }
        stderr: SplitParser {
            onRead: line => {
                if (line.trim() !== "Monitoring bus message stream." || !gate.wanted
                    || events.generation !== gate.cycle || gate.watched) return;
                gate.watched = true;
                registrationDeadline.stop();
                gate.readStatus();
            }
        }
        onStarted: {
            if (!gate.wanted || generation !== gate.cycle) { running = false; return; }
            registrationDeadline.restart();
        }
        onExited: {
            gate.invalidate();
            gate.watched = false;
            registrationDeadline.stop();
            if (gate.monitorPending) Qt.callLater(gate.startMonitor);
        }
    }

    Timer {
        id: registrationDeadline
        interval: 2000
        onTriggered: { if (!gate.watched) events.running = false; }
    }

    Process {
        id: owner
        property int generation: -1
        command: ["busctl", "--user", "--auto-start=no", "--timeout=2s", "--json=short", "call",
            "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
            "NameHasOwner", "s", gate.screenSaver]
        stdout: StdioCollector { id: ownerReply }
        onExited: code => {
            if (gate.wanted && gate.watched && generation === gate.epoch) {
                let hasOwner = false;
                try {
                    const value = JSON.parse(ownerReply.text);
                    hasOwner = code === 0 && ownerReply.text.length <= 512 && value.type === "b"
                        && Array.isArray(value.data) && value.data.length === 1 && value.data[0] === true;
                } catch (_) {}
                if (hasOwner) {
                    query.generation = generation;
                    query.running = true;
                    return;
                }
            }
            if (gate.queryAgain) Qt.callLater(gate.readStatus);
        }
    }

    Process {
        id: query
        property int generation: -1
        command: gate.wanted ? ["/usr/bin/timeout", "2s", gate.executable, "msg", "status"] : []
        stdout: StdioCollector { id: reply }
        onExited: code => {
            if (gate.wanted && gate.watched && generation === gate.epoch) {
                let safe = false;
                try { safe = code === 0 && reply.text.length <= 4096 && JSON.parse(reply.text).locked === false; }
                catch (_) {}
                gate.confirmed = safe;
            }
            if (gate.queryAgain) Qt.callLater(gate.readStatus);
        }
    }
}
