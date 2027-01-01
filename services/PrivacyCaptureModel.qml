import QtQuick
import Quickshell
import "PrivacyGraph.js" as Graph

Scope {
    id: model
    property bool graphReady: false
    property var nodes: []
    property var groups: []
    required property var nodeTypes
    property bool revealIdentity: false
    readonly property var prepared: Graph.prepare(graphReady, nodes, groups, nodeTypes)
    readonly property bool available: prepared.valid
    readonly property var trackedNodes: prepared.tracked
    readonly property var activeCaptures: Graph.describe(prepared, false)
    readonly property int activeCount: activeCaptures.length
    readonly property var captures: revealIdentity ? Graph.describe(prepared, true) : activeCaptures
}
