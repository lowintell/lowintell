import QtQuick
import qs.config
import qs.services
import qs.components

// Small status items: network, bluetooth, volume, battery, notifications, power.
Pill {
    id: root
    property string kind

    visible: kind !== "battery" || PowerService.hasBattery
    highlighted: (kind === "notifications" && UiState.panel === "notifications")
              || ((kind === "network" || kind === "bluetooth" || kind === "volume") && UiState.panel === "quicksettings")

    onClicked: m => {
        if (kind === "volume" && m.button === Qt.MiddleButton) AudioService.toggleMute();
        else if (kind === "notifications" && m.button === Qt.RightButton) NotifService.toggleDnd();
        else if (kind === "notifications") UiState.toggle("notifications");
        else if (kind === "power") PowerService.powerMenu();
        else if (m.button === Qt.RightButton && kind === "network" && Settings.modules.quickSettings) UiState.openQs("wifi");
        else if (m.button === Qt.RightButton && kind === "bluetooth" && Settings.modules.quickSettings) UiState.openQs("bluetooth");
        else if (Settings.modules.quickSettings) UiState.toggle("quicksettings");
    }
    onWheel: w => { if (kind === "volume") AudioService.step(w.angleDelta.y > 0 ? 0.05 : -0.05); }

    Row {
        height: parent.height
        spacing: 4
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            filled: root.kind === "battery"
            color: root.kind === "battery" && PowerService.percent < 20 && !PowerService.charging ? Theme.urgent
                 : root.kind === "notifications" && NotifService.dnd ? Theme.muted : Theme.text
            icon: {
                switch (root.kind) {
                case "network": return NetworkService.icon;
                case "bluetooth": return PowerService.btIcon;
                case "volume": return AudioService.icon;
                case "battery": return PowerService.batteryIcon;
                case "notifications": return NotifService.dnd ? "notifications_off" : NotifService.count > 0 ? "notifications_unread" : "notifications";
                case "power": return "power_settings_new";
                }
                return "";
            }
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: root.kind === "volume" ? Math.round(AudioService.volume * 100) + "%"
                : root.kind === "battery" ? Math.round(PowerService.percent) + "%"
                : root.kind === "notifications" && NotifService.count > 0 ? String(NotifService.count) : ""
            font.pixelSize: Theme.fontSize - 1
        }
    }
}
