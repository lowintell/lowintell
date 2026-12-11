import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs.config
import qs.services
import qs.components

// Bluetooth devices. Click: connect / disconnect, or pair a new device.
ColumnLayout {
    id: root
    signal back()
    readonly property var adapter: PowerService.adapter
    readonly property var devices: Bluetooth.devices.values
        .filter(d => d.paired || d.connected || (d.name && d.name !== d.address))
        .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    spacing: 8

    // scanning costs power, so only while this view is open
    Component.onDestruction: if (adapter && adapter.discovering) adapter.discovering = false

    function iconFor(d) {
        const i = d.icon || "";
        if (i.indexOf("headset") >= 0 || i.indexOf("headphone") >= 0) return "headphones";
        if (i.indexOf("audio") >= 0) return "speaker";
        if (i.indexOf("mouse") >= 0) return "mouse";
        if (i.indexOf("keyboard") >= 0) return "keyboard";
        if (i.indexOf("phone") >= 0) return "smartphone";
        if (i.indexOf("gaming") >= 0 || i.indexOf("joystick") >= 0) return "sports_esports";
        if (i.indexOf("computer") >= 0) return "computer";
        return "bluetooth";
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IconButton { icon: "arrow_back"; onClicked: root.back() }
        Label { text: "Bluetooth"; font.bold: true; font.pixelSize: Theme.fontSize + 2; Layout.fillWidth: true }
        IconButton {
            icon: "radar"
            active: root.adapter && root.adapter.discovering
            enabled: PowerService.btEnabled
            onClicked: root.adapter.discovering = !root.adapter.discovering
        }
        Toggle { checked: PowerService.btEnabled; onToggled: PowerService.toggleBluetooth() }
    }

    Label {
        visible: root.adapter && root.adapter.discovering
        Layout.fillWidth: true
        text: "Searching for devices… put yours in pairing mode."
        color: Theme.textDim
        font.pixelSize: Theme.fontSize - 1
    }

    Label {
        visible: !PowerService.btEnabled || root.devices.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 8
        horizontalAlignment: Text.AlignHCenter
        text: !PowerService.btAvailable ? "No Bluetooth adapter" : !PowerService.btEnabled ? "Bluetooth is off" : "No devices yet: press the radar button to search"
        color: Theme.textDim
        wrapMode: Text.Wrap
    }

    ListView {
        id: list
        visible: PowerService.btEnabled
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 320)
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: root.devices
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property var d: modelData
            readonly property bool busy: d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting
            property bool connectAfterPair: false
            width: list.width
            implicitHeight: 48
            radius: 10
            color: d.connected ? Theme.accentSoft : hover.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"

            Connections {
                target: row.d
                function onPairedChanged() { if (row.d.paired && row.connectAfterPair) { row.connectAfterPair = false; row.d.connect(); } }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10
                Icon { icon: root.iconFor(row.d); filled: row.d.connected; color: row.d.connected ? Theme.accentSoftText : Theme.text }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label { Layout.fillWidth: true; text: row.d.name || row.d.address; color: row.d.connected ? Theme.accentSoftText : Theme.text }
                    Label {
                        Layout.fillWidth: true
                        text: row.d.pairing ? "Pairing…"
                            : row.d.state === BluetoothDeviceState.Connecting ? "Connecting…"
                            : row.d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                            : row.d.connected ? "Connected" + (row.d.batteryAvailable ? " · " + Math.round(row.d.battery * 100) + "%" : "")
                            : row.d.paired ? "Paired · click to connect" : "Click to pair"
                        color: Theme.textDim
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
                IconButton {
                    visible: row.d.paired && !row.d.connected && !row.busy
                    icon: "delete"
                    implicitWidth: 28; implicitHeight: 28; iconSize: 16
                    iconColor: Theme.textDim
                    onClicked: row.d.forget()
                }
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                anchors.rightMargin: 44   // leave the forget button clickable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: !row.busy
                onClicked: {
                    if (row.d.connected) row.d.disconnect();
                    else if (row.d.paired) row.d.connect();
                    else { row.d.trusted = true; row.connectAfterPair = true; row.d.pair(); }
                }
            }
        }
    }
}
