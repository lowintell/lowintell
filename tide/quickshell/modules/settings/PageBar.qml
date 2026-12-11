import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "Bar"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Section {
        title: "Layout"
        SettingRow { label: "Position"
            Segmented { options: ["top", "bottom"]; current: Settings.bar.position; onPicked: v => Settings.bar.position = v } }
        SettingRow { label: "Style"; hint: "Floating island or edge-to-edge"
            Segmented { options: ["floating", "full"]; current: Settings.bar.style; onPicked: v => Settings.bar.style = v } }
        SettingRow { label: "Background"; hint: "Also used by the media player, quick settings, notifications and the volume pop-up. Glass is see-through with the desktop blurred behind it."
            Segmented { options: [{ value: "glass", label: "Glass" }, { value: "solid", label: "Solid" }]; current: Settings.bar.background; onPicked: v => Settings.bar.background = v } }
        SettingRow { label: "Glass opacity"; hint: "Lower is more transparent (bar and panels)"; visible: Settings.bar.background === "glass"
            Stepper { value: Settings.bar.opacity; from: 0.1; to: 1; step: 0.05; decimals: 2; onChanged: v => Settings.bar.opacity = v } }
        SettingRow { label: "Song name scrolling"; hint: "Long song names in the bar. Scrolling redraws the bar constantly, so Always uses more CPU."
            Segmented { options: [{ value: "hover", label: "On hover" }, { value: "always", label: "Always" }, { value: "off", label: "Off" }]; current: Settings.bar.songScroll; onPicked: v => Settings.bar.songScroll = v } }
        SettingRow { label: "Height"
            Stepper { value: Settings.bar.height; from: 28; to: 56; step: 2; suffix: " px"; onChanged: v => Settings.bar.height = v } }
        SettingRow { label: "Workspaces shown"
            Stepper { value: Settings.bar.workspaces; from: 1; to: 10; onChanged: v => Settings.bar.workspaces = v } }
        SettingRow { label: "Show empty workspaces"
            Toggle { checked: Settings.bar.showEmptyWorkspaces; onToggled: v => Settings.bar.showEmptyWorkspaces = v } }
    }
    Section {
        title: "Widgets"
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; font.pixelSize: Theme.fontSize - 1
            text: "Choose where each widget sits. The arrows change the order within a side." }
        Repeater {
            model: Settings.bar.widgets
            RowLayout {
                id: wrow
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 8
                Label { text: wrow.modelData.id; Layout.fillWidth: true; color: wrow.modelData.section === "off" ? Theme.muted : Theme.text }
                IconButton { icon: "keyboard_arrow_up"; implicitWidth: 28; implicitHeight: 28; enabled: wrow.index > 0; onClicked: Settings.moveWidget(wrow.modelData.id, -1) }
                IconButton { icon: "keyboard_arrow_down"; implicitWidth: 28; implicitHeight: 28; enabled: wrow.index < Settings.bar.widgets.length - 1; onClicked: Settings.moveWidget(wrow.modelData.id, 1) }
                Segmented {
                    options: [{ value: "left", label: "Left" }, { value: "center", label: "Center" }, { value: "right", label: "Right" }, { value: "off", label: "Off" }]
                    current: wrow.modelData.section
                    onPicked: v => Settings.setWidgetSection(wrow.modelData.id, v)
                }
            }
        }
    }
}
