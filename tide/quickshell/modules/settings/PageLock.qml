import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "Lockscreen"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Section {
        title: "Look"
        SettingRow { label: "Show the music that's playing"
            Toggle { checked: Settings.lock.showMedia; onToggled: v => Settings.lock.showMedia = v } }
        SettingRow { label: "Blur the wallpaper"
            Toggle { checked: Settings.lock.blur; onToggled: v => Settings.lock.blur = v } }
    }
    Section {
        title: "How it locks"
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim
            text: "SUPER+L and hypridle both run  qs ipc call lock lock.  Your password is checked through PAM (/etc/pam.d/login).\n\nIf the shell ever crashes while locked: press Ctrl+Alt+F2, log in, and run  ~/.config/quickshell/scripts/lock-rescue.sh" }
    }
}
