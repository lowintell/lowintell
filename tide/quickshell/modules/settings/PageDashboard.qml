import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "Dashboard"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Section {
        title: "Dashboard"
        SettingRow { label: "Enabled"; hint: "SUPER+D opens it. Turned off, nothing of it is loaded."
            Toggle { checked: Settings.modules.dashboard; onToggled: v => Settings.modules.dashboard = v } }
        SettingRow { label: "Slides in from"; visible: Settings.modules.dashboard
            Segmented {
                options: [{ value: "left", label: "Left" }, { value: "right", label: "Right" }, { value: "top", label: "Top" }, { value: "bottom", label: "Bottom" }]
                current: Settings.dashboard.edge
                // a new edge starts from the original card order, so a layout arranged
                // for one edge doesn't end up scrambled on another
                onPicked: v => { if (v !== Settings.dashboard.edge) { Settings.dashboard.edge = v; Settings.resetCardOrder(); } }
            } }
        SettingRow {
            visible: Settings.modules.dashboard
            label: Settings.dashboard.edge === "left" || Settings.dashboard.edge === "right" ? "Width" : "Height"
            hint: "In pixels. Top and bottom put the cards side by side."
            Row {
                spacing: 6
                // back to the default size (440 px); hidden when already there
                IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "restart_alt"; visible: Settings.dashboard.size !== 440; implicitWidth: 32; implicitHeight: 32; onClicked: Settings.dashboard.size = 440 }
                Stepper { anchors.verticalCenter: parent.verticalCenter; value: Settings.dashboard.size; from: 300; to: 1000; step: 20; suffix: " px"; onChanged: v => Settings.dashboard.size = v }
            } }
        SettingRow { label: "Reset card order"; visible: Settings.modules.dashboard
            IconButton { icon: "restart_alt"; onClicked: Settings.resetCardOrder() } }
        SettingRow { label: "Open it now"; visible: Settings.modules.dashboard
            IconButton { icon: "dashboard"; onClicked: UiState.toggle("dashboard") } }
    }
    Section {
        title: "Cards"
        visible: Settings.modules.dashboard
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; font.pixelSize: Theme.fontSize - 1
            text: "Pick what the dashboard shows. Change the order with the arrows, or drag a card by its handle (top-right corner, on hover) right on the dashboard. Switching the edge resets the order." }
        Repeater {
            model: Settings.dashboard.cards
            RowLayout {
                id: crow
                required property var modelData
                required property int index
                readonly property var names: ({ clock: "Clock & greeting", calendar: "Calendar", weather: "Weather",
                    system: "System (CPU, temperature, fan, memory, disk)", media: "Now playing", notifications: "Notifications", build: "Portage (what emerge is building)" })
                Layout.fillWidth: true
                spacing: 8
                Label { text: crow.names[crow.modelData.id] || crow.modelData.id; Layout.fillWidth: true; color: crow.modelData.on ? Theme.text : Theme.muted }
                IconButton { icon: "keyboard_arrow_up"; implicitWidth: 28; implicitHeight: 28; enabled: crow.index > 0; onClicked: Settings.moveCard(crow.modelData.id, -1) }
                IconButton { icon: "keyboard_arrow_down"; implicitWidth: 28; implicitHeight: 28; enabled: crow.index < Settings.dashboard.cards.length - 1; onClicked: Settings.moveCard(crow.modelData.id, 1) }
                Toggle { checked: crow.modelData.on; onToggled: v => Settings.setCard(crow.modelData.id, v) }
            }
        }
    }
    Section {
        title: "Portage"
        visible: Settings.modules.dashboard
        SettingRow { label: "Notify when an update ends"; hint: "A notification when emerge finishes or a package fails to build. Nothing for Ctrl+C."
            Toggle { checked: Settings.dashboard.buildNotify; onToggled: v => Settings.dashboard.buildNotify = v } }
    }
    Section {
        title: "Weather"
        visible: Settings.modules.dashboard
        SettingRow { label: "City"; hint: "Weather from Open-Meteo (free, no account). Only this name is sent; it updates at most every 30 minutes, only while the dashboard is open."
            TextField { value: Settings.dashboard.weatherCity; onCommitted: t => Settings.dashboard.weatherCity = t.trim() } }
        SettingRow { label: "Units"
            Segmented { options: [{ value: "c", label: "°C" }, { value: "f", label: "°F" }]; current: Settings.dashboard.weatherUnits; onPicked: v => Settings.dashboard.weatherUnits = v } }
        SettingRow { label: "Right now"; visible: WeatherService.city !== ""
            hint: WeatherService.error || (WeatherService.data ? WeatherService.data.place + ": " + WeatherService.data.current.temp + WeatherService.unit + ", " + WeatherService.words(WeatherService.data.current.code) : "Open the dashboard to fetch it") }
    }
}
