import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Scope {
    id: service
    property bool revealIdentity: false
    readonly property bool available: capture.available
    readonly property int activeCount: capture.activeCount
    readonly property var captures: capture.captures

    PrivacyCaptureModel {
        id: capture
        graphReady: Pipewire.ready
        nodes: graphReady ? Pipewire.nodes.values : []
        groups: graphReady ? Pipewire.linkGroups.values : []
        nodeTypes: ({ audioInput: PwNodeType.AudioInStream, videoSource: PwNodeType.VideoSource,
            videoSink: PwNodeType.VideoSink, untracked: PwNodeType.Untracked })
        revealIdentity: service.revealIdentity
    }
    PwObjectTracker { objects: capture.trackedNodes }
}
