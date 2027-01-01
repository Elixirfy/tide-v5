import QtQuick
import Quickshell
import Quickshell.Services.UPower

Scope {
    id: service
    // Prefer UPower aggregate/laptop battery, never a wireless peripheral.
    readonly property var display: UPower.displayDevice
    readonly property var device: {
        if (display?.ready && display.type === UPowerDeviceType.Battery && display.isPresent)
            return display;
        return UPower.devices.values.find(d => d.ready && d.isLaptopBattery && d.isPresent) || null;
    }
    readonly property bool available: device !== null && Number.isFinite(device.percentage)
    readonly property int percent: available ? Math.round(Math.max(0, Math.min(1, device.percentage)) * 100) : 0
    readonly property bool charging: available && device.state === UPowerDeviceState.Charging
    readonly property bool fullyCharged: available && device.state === UPowerDeviceState.FullyCharged
    readonly property bool onBattery: available && UPower.onBattery
    readonly property real timeSeconds: available ? Math.max(0, charging ? device.timeToFull : device.timeToEmpty) : 0
    readonly property real powerWatts: available && Number.isFinite(device.changeRate) ? Math.abs(device.changeRate) : 0
}
