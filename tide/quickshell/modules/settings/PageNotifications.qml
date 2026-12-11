import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "Notifications"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Section {
        title: "Behaviour"
        SettingRow { label: "Do not disturb"; hint: "Hide pop-ups (critical ones still show). History still fills."
            Toggle { checked: Settings.notifications.dnd; onToggled: v => Settings.notifications.dnd = v } }
        SettingRow { label: "Position"
            Segmented {
                options: [{ value: "top-left", label: "↖" }, { value: "top-right", label: "↗" }, { value: "bottom-left", label: "↙" }, { value: "bottom-right", label: "↘" }]
                current: Settings.notifications.position
                onPicked: v => Settings.notifications.position = v
            } }
        SettingRow { label: "Pop-up time"; hint: "How long pop-ups stay on screen. 0 keeps them until you close them. Hovering a pop-up pauses it."
            Stepper { value: Settings.notifications.timeout; from: 0; to: 60; suffix: " s"; onChanged: v => Settings.notifications.timeout = v } }
        SettingRow { label: "Let apps choose"; hint: "On: apps that set their own time (Discord, Firefox…) use it instead of yours"
            Toggle { checked: Settings.notifications.appTimeouts; onToggled: v => Settings.notifications.appTimeouts = v } }
        SettingRow { label: "Max pop-ups on screen"
            Stepper { value: Settings.notifications.maxPopups; from: 1; to: 8; onChanged: v => Settings.notifications.maxPopups = v } }
        SettingRow { label: "History size"
            Stepper { value: Settings.notifications.historyLimit; from: 10; to: 200; step: 10; onChanged: v => Settings.notifications.historyLimit = v } }
    }
    Section {
        title: "Test"
        SettingRow { label: "Send a test notification"
            IconButton { icon: "send"; onClicked: Quickshell.execDetached(["notify-send", "-a", "Tide", "Hello from Tide", "Notifications are handled by the shell."]) } }
        SettingRow { label: "Clear history (" + NotifService.count + ")"
            IconButton { icon: "delete_sweep"; onClicked: NotifService.clearAll() } }
    }
}
