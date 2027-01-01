import QtQuick
import Quickshell
import "../config"

Scope {
    id: timer
    property int durationSeconds: 300
    property int remainingSeconds: durationSeconds
    property real deadline: 0
    readonly property bool running: deadline > 0
    readonly property string formatted: {
        const minutes = Math.floor(remainingSeconds / 60);
        const seconds = remainingSeconds % 60;
        return I18n.digits(String(minutes).padStart(2, "0") + ":" + String(seconds).padStart(2, "0"), false);
    }
    signal finished()

    function select(seconds: int): bool {
        if (seconds < 1 || seconds > 3600) return false;
        deadline = 0;
        durationSeconds = seconds;
        remainingSeconds = seconds;
        return true;
    }

    function start(): void {
        if (running) return;
        if (remainingSeconds === 0) reset();
        deadline = Date.now() + remainingSeconds * 1000;
    }

    function pause(): void {
        if (!running) return;
        updateRemaining();
        deadline = 0;
    }

    function reset(): void { select(durationSeconds); }

    function updateRemaining(): void {
        if (!running) return;
        remainingSeconds = Math.max(0, Math.ceil((deadline - Date.now()) / 1000));
        if (remainingSeconds === 0) {
            deadline = 0;
            finished();
        }
    }

    // Wake at next second boundary; recompute from deadline.
    function armTick(): void {
        if (!running) return;
        const left = deadline - Date.now();
        const next = left - (Math.ceil(left / 1000) - 1) * 1000;
        // Clamp next tick to avoid spinning near the clock boundary.
        tick.interval = left <= 0 ? 16 : Math.max(16, Math.min(1000, Math.ceil(next)));
        tick.restart();
    }

    onRunningChanged: { if (running) armTick(); else tick.stop(); }
    Timer {
        id: tick
        onTriggered: {
            timer.updateRemaining();
            timer.armTick();
        }
    }
}
