import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Scope {
    id: service
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var output: sink?.audio ?? null
    readonly property var input: source?.audio ?? null
    readonly property bool available: (sink?.ready ?? false) && output !== null
    readonly property string deviceName: available ? (sink.nickname || sink.description || sink.name || "") : ""
    readonly property bool micAvailable: (source?.ready ?? false) && input !== null
    readonly property real volume: output?.volume ?? 0
    readonly property bool muted: output?.muted ?? false
    readonly property bool micMuted: input?.muted ?? false
    signal changed(real value, bool muted)

    PwObjectTracker {
        objects: [service.sink, service.source].filter(node => node !== null)
    }

    function setVolume(value: real): void {
        if (available) output.volume = Math.max(0, Math.min(1, value));
    }
    function toggleMute(): void { if (available) output.muted = !output.muted; }
    function toggleMic(): void { if (micAvailable) input.muted = !input.muted; }

    Timer {
        id: settle
        interval: 450
    }
    onAvailableChanged: settle.restart()
    onSinkChanged: settle.restart()
    onVolumeChanged: { if (available && !settle.running) changed(volume, muted); }
    onMutedChanged: { if (available && !settle.running) changed(volume, muted); }
}
