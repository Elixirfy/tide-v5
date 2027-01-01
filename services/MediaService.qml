import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Scope {
    id: service
    readonly property var player: {
        const players = Mpris.players.values.filter(candidate => candidate.trackTitle || candidate.isPlaying);
        return players.find(candidate => candidate.isPlaying) || players[0] || null;
    }
    readonly property bool available: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist || player?.identity || ""
    readonly property string artwork: player?.trackArtUrl || ""
    readonly property bool canToggle: player?.canTogglePlaying ?? false
    readonly property bool canPrev: player?.canGoPrevious ?? false
    readonly property bool canNext: player?.canGoNext ?? false
    readonly property bool progressSupported: (player?.positionSupported ?? false)
        && (player?.lengthSupported ?? false) && Number.isFinite(player.length) && player.length > 0
    readonly property real progress: progressSupported
        ? Math.max(0, Math.min(1, (player.position || 0) / player.length)) : 0

    // Only visible UI requests MPRIS progress; no background polling.
    function refreshProgress(): void {
        if (progressSupported) player.positionChanged();
    }

    function toggle(): void { if (canToggle) player.togglePlaying(); }
    function previous(): void { if (canPrev) player.previous(); }
    function next(): void { if (canNext) player.next(); }
}
