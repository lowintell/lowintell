import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "General"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Section {
        title: "Look"
        SettingRow { label: "Font"; hint: "Any installed font family"
            TextField { value: Settings.general.font; onCommitted: t => Settings.general.font = t } }
        SettingRow { label: "Font size"
            Stepper { value: Settings.general.fontSize; from: 9; to: 20; suffix: " px"; onChanged: v => Settings.general.fontSize = v } }
        SettingRow { label: "Corner radius"
            Stepper { value: Settings.general.radius; from: 0; to: 28; suffix: " px"; onChanged: v => Settings.general.radius = v } }
        SettingRow { label: "Animations"
            Toggle { checked: Settings.general.animations; onToggled: v => Settings.general.animations = v } }
        SettingRow { label: "24-hour clock"
            Toggle { checked: Settings.general.use24h; onToggled: v => Settings.general.use24h = v } }
    }
    Section {
        title: "Power profiles (tuned)"
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; font.pixelSize: Theme.fontSize - 1
            text: "Which tuned profile each quick-settings button switches to. See all of them with:  tuned-adm list" }
        SettingRow { label: "Saver"
            TextField { value: Settings.power.saver; onCommitted: t => Settings.power.saver = t.trim() } }
        SettingRow { label: "Balanced"
            TextField { value: Settings.power.balanced; onCommitted: t => Settings.power.balanced = t.trim() } }
        SettingRow { label: "Performance"
            TextField { value: Settings.power.performance; onCommitted: t => Settings.power.performance = t.trim() } }
    }
}
