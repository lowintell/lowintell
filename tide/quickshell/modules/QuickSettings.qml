import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Left-click a tile to toggle it. Right-click Wi-Fi / Bluetooth (or click the ›)
// to see networks and devices.
Popout {
    id: qs
    name: "quicksettings"
    align: "right"
    contentWidth: 400
    // 0 = main view, 1 = Wi-Fi/Bluetooth view. Animating this one number crossfades and slides
    // the two views and glides the panel height between their sizes, all in one motion.
    property real detail: UiState.qsDetail !== "" ? 1 : 0
    Behavior on detail {
        enabled: qs.open      // closing the panel resets to the main view instantly, no animation
        NumberAnimation { duration: Theme.anim * 1.3; easing.type: Easing.OutCubic }
    }
    // the detail view stays loaded while it animates out
    property string shownDetail: ""
    Connections { target: UiState; function onQsDetailChanged() { if (UiState.qsDetail !== "") qs.shownDetail = UiState.qsDetail; } }
    readonly property real slide: 14

    // the target size; Popout animates the box towards it
    contentHeight: (UiState.qsDetail !== "" && detailView.item ? detailView.implicitHeight : mainView.implicitHeight) + 32

    onOpenChanged: {
        if (open) { BrightnessService.refresh(); NetworkService.refresh(); PowerProfileService.refresh(); }
        else UiState.qsDetail = "";
    }

    component Tile: Rectangle {
        id: tile
        property string icon
        property string label
        property string sub: ""
        property bool active: false
        property bool hasDetail: false
        // one place decides the text colour, so it always contrasts with the tile
        readonly property color fg: active ? Theme.accentSoftText : Theme.text
        readonly property color fgDim: active ? Theme.alpha(Theme.accentSoftText, 0.75) : Theme.textDim
        signal clicked()
        signal openDetail()
        Layout.fillWidth: true
        implicitHeight: 58
        radius: Theme.radius - 4
        color: active ? Theme.accentSoft : area.containsMouse ? Theme.alpha(Theme.surfaceHi, 0.8) : Theme.card
        border.width: 1
        border.color: active ? Theme.accent : Theme.alpha(Theme.border, 0.5)
        Behavior on color { ColorAnimation { duration: Theme.anim } }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => (m.button === Qt.RightButton && tile.hasDetail) ? tile.openDetail() : tile.clicked()
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: tile.hasDetail ? 4 : 12
            spacing: 10
            Icon { icon: tile.icon; size: 22; filled: tile.active; color: tile.fg }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { Layout.fillWidth: true; text: tile.label; font.bold: true; color: tile.fg }
                Label { Layout.fillWidth: true; text: tile.sub; visible: text !== ""; color: tile.fgDim; font.pixelSize: Theme.fontSize - 2 }
            }
            IconButton {
                visible: tile.hasDetail
                icon: "chevron_right"
                implicitWidth: 28; implicitHeight: 28
                iconColor: tile.fg
                onClicked: tile.openDetail()
            }
        }
    }

    // ---------- detail views ----------
    Loader {
        id: detailView
        width: parent.width
        active: qs.shownDetail !== "" && (UiState.qsDetail !== "" || qs.detail > 0)
        visible: qs.detail > 0.01
        opacity: qs.detail
        x: qs.slide * (1 - qs.detail)
        sourceComponent: qs.shownDetail === "wifi" ? wifiView : btView
        Component { id: wifiView; QsWifiView { onBack: UiState.qsDetail = "" } }
        Component { id: btView; QsBluetoothView { onBack: UiState.qsDetail = "" } }
    }

    // ---------- main view ----------
    ColumnLayout {
        id: mainView
        visible: qs.detail < 0.99
        enabled: UiState.qsDetail === ""
        opacity: 1 - qs.detail
        x: -qs.slide * qs.detail
        width: parent.width
        spacing: 10

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8
            Tile {
                icon: NetworkService.icon
                label: "Wi-Fi"
                sub: NetworkService.kind === "ethernet" ? "Wired" : NetworkService.connected ? NetworkService.name : NetworkService.wifiEnabled ? "Not connected" : "Off"
                active: NetworkService.wifiEnabled
                hasDetail: true
                onClicked: NetworkService.setWifi(!NetworkService.wifiEnabled)
                onOpenDetail: UiState.qsDetail = "wifi"
            }
            Tile {
                icon: PowerService.btIcon
                label: "Bluetooth"
                sub: !PowerService.btAvailable ? "No adapter" : PowerService.btConnected.length ? PowerService.btConnected.map(d => d.name).join(", ") : PowerService.btEnabled ? "On" : "Off"
                active: PowerService.btEnabled
                hasDetail: PowerService.btAvailable
                onClicked: PowerService.toggleBluetooth()
                onOpenDetail: UiState.qsDetail = "bluetooth"
            }
            Tile {
                icon: NotifService.dnd ? "notifications_off" : "notifications"
                label: "Do not disturb"
                sub: NotifService.dnd ? "Pop-ups hidden" : "Pop-ups shown"
                active: NotifService.dnd
                onClicked: NotifService.toggleDnd()
            }
            Tile {
                icon: "coffee"
                label: "Keep awake"
                sub: UiState.caffeine ? "Won't auto-lock or sleep" : "Auto-lock as usual"
                active: UiState.caffeine
                onClicked: UiState.caffeine = !UiState.caffeine
            }
            Tile {
                Layout.columnSpan: 2
                icon: "screenshot_region"
                label: "Screenshot mode"
                sub: UiState.screenshotMode ? "Panels stay open when you click off them" : "Panels close when you click off them"
                active: UiState.screenshotMode
                onClicked: UiState.screenshotMode = !UiState.screenshotMode
            }
        }

        Card {
            Layout.fillWidth: true
            implicitHeight: sliders.implicitHeight + 20
            ColumnLayout {
                id: sliders
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 12
                spacing: 6
                Slider {
                    Layout.fillWidth: true
                    icon: AudioService.icon
                    value: AudioService.volume
                    onMoved: v => AudioService.setVolume(v)
                    onIconClicked: AudioService.toggleMute()
                }
                Slider {
                    Layout.fillWidth: true
                    visible: BrightnessService.available
                    icon: "brightness_medium"
                    value: BrightnessService.value
                    onMoved: v => BrightnessService.set(v)
                }
            }
        }

        // power profiles (tuned)
        Card {
            visible: PowerProfileService.available
            Layout.fillWidth: true
            implicitHeight: profCol.implicitHeight + 20
            ColumnLayout {
                id: profCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    Label { text: "Power profile"; color: Theme.textDim; font.pixelSize: Theme.fontSize - 1; Layout.fillWidth: true }
                    Label {
                        visible: PowerProfileService.current === "" && PowerProfileService.active !== ""
                        text: "tuned: " + PowerProfileService.active
                        color: Theme.muted
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: PowerProfileService.profiles
                        Rectangle {
                            id: prof
                            required property var modelData
                            readonly property bool sel: PowerProfileService.current === modelData.key
                            Layout.fillWidth: true
                            implicitHeight: 52
                            radius: 10
                            color: sel ? Theme.accent : profHover.containsMouse ? Theme.alpha(Theme.text, 0.08) : Theme.alpha(Theme.overlay, 0.6)
                            Behavior on color { ColorAnimation { duration: Theme.anim } }
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 0
                                Icon { Layout.alignment: Qt.AlignHCenter; icon: prof.modelData.icon; filled: prof.sel; color: prof.sel ? Theme.accentText : Theme.text }
                                Label { Layout.alignment: Qt.AlignHCenter; text: prof.modelData.label; font.pixelSize: Theme.fontSize - 2; color: prof.sel ? Theme.accentText : Theme.text }
                            }
                            MouseArea { id: profHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfileService.set(prof.modelData.key) }
                        }
                    }
                }
                Label {
                    visible: PowerProfileService.error !== ""
                    Layout.fillWidth: true
                    text: PowerProfileService.error
                    color: Theme.urgent
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            IconButton { icon: AudioService.micMuted ? "mic_off" : "mic"; active: AudioService.micMuted; onClicked: AudioService.toggleMic() }
            Item { Layout.fillWidth: true }
            IconButton { icon: "settings"; onClicked: UiState.openSettings() }
            IconButton { icon: "lock"; visible: Settings.modules.lockscreen; onClicked: LockService.lock() }
            IconButton { icon: "power_settings_new"; onClicked: { UiState.close(); PowerService.powerMenu(); } }
        }
    }
}
