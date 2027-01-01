import QtQuick
import Quickshell
import Quickshell.Networking

Scope {
    id: service
    readonly property bool available: Networking.backend === NetworkBackendType.NetworkManager
    readonly property var devices: Networking.devices.values
    readonly property var wifiDevices: devices.filter(d => d.type === DeviceType.Wifi)
    readonly property bool wifiAvailable: available && wifiDevices.length > 0
    readonly property bool wifiHardwareEnabled: wifiAvailable && Networking.wifiHardwareEnabled
    readonly property bool wifiEnabled: wifiAvailable && Networking.wifiEnabled
    readonly property bool wifiConnected: wifiAvailable && wifiDevices.some(d => d.connected)
    readonly property bool wiredConnected: available && devices.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property bool connected: wifiConnected || wiredConnected
    readonly property var activeWifi: {
        const active = wifiDevices.find(d => d.connected);
        return active ? active.networks.values.find(n => n.connected) || null : null;
    }
    readonly property string ssid: activeWifi?.name || ""
    readonly property real signalStrength: activeWifi ? Math.max(0, Math.min(1, activeWifi.signalStrength)) : 0

    // No scans, credentials or secret agent; detailed management in Noctalia.
    function toggleWifi(): void {
        if (wifiHardwareEnabled) Networking.wifiEnabled = !Networking.wifiEnabled;
    }
}
