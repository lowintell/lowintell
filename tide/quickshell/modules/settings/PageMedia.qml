import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

ColumnLayout {
    spacing: 14
    Label { text: "Media"; font.pixelSize: Theme.fontSize + 8; font.bold: true }
    Section {
        title: "Player"
        SettingRow { label: "Preferred player"; hint: "Shown first when several are open (matches the MPRIS name)"
            TextField { value: Settings.media.preferredPlayer; onCommitted: t => Settings.media.preferredPlayer = t.trim() } }
        SettingRow { label: "Players right now"; hint: MediaService.players.map(p => p.identity).join(", ") || "none" }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; font.pixelSize: Theme.fontSize - 1
            text: "Album art for Firefox is read from Firefox's own artwork cache (~/.config/mozilla/firefox/firefox-mpris), no downloads." }
    }
    Section {
        title: "Equalizer"
        SettingRow { label: "Equalizer for Firefox"
            hint: "10-band EQ that only changes Firefox's sound (Discord, games and the rest stay as they are). Open it from the button in the media panel."
            Toggle { checked: Settings.media.eqEnabled; onToggled: v => Settings.media.eqEnabled = v } }
        SettingRow { label: "Open equalizer"
            IconButton { icon: "equalizer"; onClicked: UiState.open("equalizer") } }
    }
    Section {
        title: "Album art & visualizer"
        SettingRow { label: "Spin the album art"; hint: "Circular art turns like a record while music plays"
            Toggle { checked: Settings.media.rotateArt; onToggled: v => Settings.media.rotateArt = v } }
        SettingRow { label: "Audio visualizer"; hint: "cava spectrum ring around the art. Runs only while the media panel is open and music plays."
            Toggle { checked: Settings.media.visualizer; onToggled: v => Settings.media.visualizer = v } }
        SettingRow { label: "Bars"; visible: Settings.media.visualizer
            Stepper { value: Settings.media.visualizerBars; from: 24; to: 128; step: 8; onChanged: v => Settings.media.visualizerBars = v } }
        SettingRow { label: "Frame rate"; hint: "30 is smooth enough and lighter on the CPU"; visible: Settings.media.visualizer
            Segmented { options: [30, 60]; current: Settings.media.visualizerFps; onPicked: v => Settings.media.visualizerFps = v } }
        SettingRow { label: "Listens to"; visible: Settings.media.visualizer
            hint: Settings.media.visualizerSource === "firefox"
                ? "Only Firefox's audio, so Discord calls and other sounds don't move it. Stays still if the music plays somewhere else."
                : "Everything coming out of your speakers or headphones."
            Segmented {
                options: [{ value: "firefox", label: "Firefox only" }, { value: "all", label: "All sound" }]
                current: Settings.media.visualizerSource
                onPicked: v => Settings.media.visualizerSource = v
            } }
    }
}
