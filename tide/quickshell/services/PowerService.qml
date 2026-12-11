pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Bluetooth

// Battery (UPower) and Bluetooth (BlueZ), both pushed over D-Bus.
Singleton {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && battery.ready && battery.isLaptopBattery
    readonly property real percent: !battery ? 0 : battery.percentage > 1 ? battery.percentage : battery.percentage * 100
    readonly property bool charging: battery ? (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged) : false
    readonly property string batteryIcon: {
        if (charging) return "battery_charging_full";
        if (percent > 90) return "battery_full";
        const bars = Math.max(0, Math.min(6, Math.floor(percent / 15)));
        return "battery_" + bars + "_bar";
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: adapter !== null
    readonly property bool btEnabled: adapter ? adapter.enabled : false
    readonly property var btConnected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property string btIcon: !btEnabled ? "bluetooth_disabled" : btConnected.length ? "bluetooth_connected" : "bluetooth"
    function toggleBluetooth() { if (adapter) adapter.enabled = !adapter.enabled; }

    // power menu
    function powerMenu() { wlogout.running = true; }
    Process { id: wlogout; command: ["wlogout", "-b", "5", "-p", "layer-shell"] }
}
