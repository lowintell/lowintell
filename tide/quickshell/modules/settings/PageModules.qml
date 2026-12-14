import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "Modules"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim
        text: "Switch whole parts of the shell on or off. Disabled modules are unloaded and use no resources." }
    Section {
        title: ""
        Repeater {
            model: [
                { key: "bar", label: "Bar", hint: "The top/bottom bar on every monitor" },
                { key: "media", label: "Media player", hint: "Now-playing widget and panel (SUPER+M)" },
                { key: "notifications", label: "Notifications", hint: "The shell's own notification daemon: popups, history, do-not-disturb" },
                { key: "quickSettings", label: "Quick settings", hint: "Wi-Fi, Bluetooth, volume, brightness (SUPER+A)" },
                { key: "lockscreen", label: "Lockscreen", hint: "When off, hypridle falls back to swaylock" },
                { key: "osd", label: "Volume OSD", hint: "Pop-up when the volume changes" },
                { key: "dashboard", label: "Dashboard", hint: "Clock, calendar, weather, system stats, media and notifications (SUPER+D)" },
                { key: "clipboard", label: "Clipboard history", hint: "Search, copy and delete past copies, with image previews (SUPER+V)" },
                { key: "launcher", label: "App launcher", hint: "Search and open apps, quick maths, shut down, icon themes (SUPER+R)" }
            ]
            SettingRow {
                id: mrow
                required property var modelData
                label: modelData.label
                hint: modelData.hint
                Toggle { checked: Settings.modules[mrow.modelData.key]; onToggled: v => Settings.modules[mrow.modelData.key] = v }
            }
        }
    }
}
