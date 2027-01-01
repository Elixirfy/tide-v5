import QtQuick

QtObject {
    id: travel
    required property int count
    property real position: 0
    property int destination: 0
    readonly property bool moving: glide.running
    readonly property int middle: Math.round(position)

    function wrap(value: int, size: int): int {
        return size > 0 ? ((value % size) + size) % size : 0;
    }
    function virtualAt(poolIndex: int): int {
        // Remap only a fully offscreen slot; visible items retain their identities.
        return count < 5 ? poolIndex : middle + wrap(poolIndex - middle + 3, 7) - 3;
    }
    function actualAt(virtualIndex: int): int {
        return count < 5 ? (virtualIndex < count ? virtualIndex : -1) : wrap(virtualIndex, count);
    }
    function reset(index: int): void {
        glide.stop();
        destination = Math.max(0, index);
        position = destination;
    }
    function sync(index: int): void {
        if (index < 0 || count <= 0 || (count < 5 ? destination !== index : wrap(destination, count) !== index))
            reset(index);
    }
    function goTo(index: int, delta: int): void {
        if (count <= 1 || index < 0 || index >= count) return;
        const next = count < 5 ? index : destination + delta;
        if (count >= 5 && wrap(next, count) !== index) { reset(index); return; }
        glide.stop();
        destination = next;
        const length = Math.abs(destination - position);
        if (length < .001) { position = destination; return; }
        glide.from = position;
        glide.to = destination;
        glide.duration = Math.round(Math.min(375, 275 + 42 * Math.max(0, length - 1)));
        glide.start();
    }
    property NumberAnimation glide: NumberAnimation {
        target: travel
        property: "position"
        easing.type: Easing.OutCubic
    }
}
