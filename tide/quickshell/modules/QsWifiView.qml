import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Wi-Fi networks. Click: connect (asks for a password if needed) or disconnect.
ColumnLayout {
    id: root
    signal back()
    property string askFor: ""   // SSID whose password field is open
    spacing: 8

    Component.onCompleted: NetworkService.scan()

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IconButton { icon: "arrow_back"; onClicked: root.back() }
        Label { text: "Wi-Fi"; font.bold: true; font.pixelSize: Theme.fontSize + 2; Layout.fillWidth: true }
        IconButton {
            icon: "refresh"
            enabled: !NetworkService.scanning && NetworkService.wifiEnabled
            RotationAnimation on rotation { running: NetworkService.scanning; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
            onClicked: NetworkService.scan()
        }
        Toggle { checked: NetworkService.wifiEnabled; onToggled: v => { NetworkService.setWifi(v); if (v) NetworkService.scan(); } }
    }

    Label {
        visible: NetworkService.error !== ""
        Layout.fillWidth: true
        text: NetworkService.error
        color: Theme.urgent
        wrapMode: Text.Wrap
        font.pixelSize: Theme.fontSize - 1
    }

    Label {
        visible: !NetworkService.wifiEnabled || (NetworkService.networks.length === 0 && !NetworkService.scanning)
        Layout.fillWidth: true
        Layout.topMargin: 8
        horizontalAlignment: Text.AlignHCenter
        text: NetworkService.wifiEnabled ? "No networks found" : "Wi-Fi is off"
        color: Theme.textDim
    }

    ListView {
        id: list
        visible: NetworkService.wifiEnabled
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 320)
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: NetworkService.networks
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property bool asking: root.askFor === modelData.ssid
            readonly property bool busy: NetworkService.busySsid === modelData.ssid
            width: list.width
            implicitHeight: col.implicitHeight + 16
            radius: 10
            color: modelData.active ? Theme.accentSoft : hover.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"

            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const n = row.modelData;
                    if (n.active) NetworkService.disconnect();
                    else if (n.known || !n.secure) NetworkService.connectTo(n.ssid, "");
                    else root.askFor = row.asking ? "" : n.ssid;
                }
            }

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                RowLayout {
                    spacing: 10
                    Icon {
                        icon: row.modelData.signal > 75 ? "signal_wifi_4_bar" : row.modelData.signal > 50 ? "network_wifi_3_bar"
                            : row.modelData.signal > 25 ? "network_wifi_2_bar" : "network_wifi_1_bar"
                        filled: true
                        color: row.modelData.active ? Theme.accentSoftText : Theme.text
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label { Layout.fillWidth: true; text: row.modelData.ssid; color: row.modelData.active ? Theme.accentSoftText : Theme.text }
                        Label {
                            Layout.fillWidth: true
                            text: row.busy ? "Connecting…" : row.modelData.active ? "Connected · click to disconnect"
                                : row.modelData.known ? "Saved" : row.modelData.secure ? "Secured" : "Open"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontSize - 2
                        }
                    }
                    Icon { icon: "lock"; size: 15; visible: row.modelData.secure; color: Theme.textDim }
                }
                // password entry for new secured networks
                RowLayout {
                    visible: row.asking
                    Layout.fillWidth: true
                    spacing: 6
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 8
                        color: Theme.overlay
                        border.width: 1
                        border.color: pw.activeFocus ? Theme.accent : Theme.border
                        TextInput {
                            id: pw
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            clip: true
                            onVisibleChanged: if (visible) forceActiveFocus(); else text = ""
                            onAccepted: { NetworkService.connectTo(row.modelData.ssid, text); text = ""; root.askFor = ""; }
                            Keys.onEscapePressed: root.askFor = ""
                        }
                        Label { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "Password"; color: Theme.muted; visible: pw.text === "" }
                    }
                    IconButton { icon: "arrow_forward"; active: true; onClicked: pw.accepted() }
                }
            }
        }
    }
}
