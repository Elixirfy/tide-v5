pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: preference
    property bool ready: false
    property bool requested: false
    property bool storageError: false
    property bool saving: false
    property bool writingValue: false
    readonly property bool canToggle: Config.enableNotificationIsland && ready
    readonly property bool enabled: canToggle && requested
    readonly property var command: ["/usr/bin/python3",
        decodeURIComponent(String(Qt.resolvedUrl("notification_preference.py")).replace(/^file:\/\//, "")),
        Quickshell.stateDir]

    function setEnabled(value: bool): bool {
        if (!canToggle || requested === value) return false;
        requested = value;
        storageError = false;
        saveLatest();
        return true;
    }

    function saveLatest(): void {
        if (saving) return;
        saving = true;
        writingValue = requested;
        storage.command = command.concat(["write", writingValue ? "true" : "false"]);
        storage.running = true;
    }

    function finishSave(success: bool): void {
        saving = false;
        storageError = !success;
        if (requested !== writingValue) Qt.callLater(preference.saveLatest);
    }

    Component.onCompleted: {
        storage.command = command.concat(["read"]);
        storage.running = true;
    }

    Process {
        id: storage
        stdout: StdioCollector { id: output }
        stderr: SplitParser { onRead: _line => {} }
        onExited: code => {
            const value = output.text.trim();
            if (!preference.ready) {
                // Missing state uses Config's default; malformed/unreadable stays off.
                preference.requested = code === 0 && (value === "true" || value === "missing");
                preference.storageError = code !== 0 || !["true", "false", "missing"].includes(value);
                preference.ready = true;
            } else {
                preference.finishSave(code === 0 && value === "ok");
            }
        }
    }
}
