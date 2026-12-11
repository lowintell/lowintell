import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.components

// Volume pop-up near the bottom of the screen. Click-through.
PanelWindow {
    id: win
    property bool shown: false
    property bool armed: false

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: shown || box.opacity > 0
    color: "transparent"
    WlrLayershell.namespace: "tide-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    margins.bottom: 90
    implicitWidth: 280
    implicitHeight: 52
    mask: Region {}

    // ignore the values Pipewire reports at startup
    Timer { running: true; interval: 2000; onTriggered: win.armed = true }
    Timer { id: hide; interval: 1400; onTriggered: win.shown = false }
    function poke() { if (armed) { shown = true; hide.restart(); } }
    Connections {
        target: AudioService
        function onVolumeChanged() { win.poke(); }
        function onMutedChanged() { win.poke(); }
    }

    Rectangle {
        id: box
        anchors.fill: parent
        radius: height / 2
        color: Theme.panel
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.8)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            spacing: 12
            Icon { icon: AudioService.icon; size: 22 }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Theme.overlay
                Rectangle {
                    width: parent.width * Math.min(1, AudioService.muted ? 0 : AudioService.volume)
                    height: parent.height
                    radius: 4
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: 120 } }
                }
            }
            Label { text: AudioService.muted ? "muted" : Math.round(AudioService.volume * 100) + "%"; Layout.preferredWidth: 46; horizontalAlignment: Text.AlignRight }
        }
    }
}
