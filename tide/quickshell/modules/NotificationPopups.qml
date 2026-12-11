import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.components

// On-screen notifications. Each one hides after its timeout (paused while hovered)
// but stays in the notification center until dismissed.
PanelWindow {
    id: win
    readonly property string pos: Settings.notifications.position
    readonly property bool atTop: pos.indexOf("top") === 0

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: NotifService.popups.length > 0
    color: "transparent"
    WlrLayershell.namespace: "tide-popups"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    anchors.top: atTop
    anchors.bottom: !atTop
    anchors.right: pos.indexOf("right") >= 0
    anchors.left: pos.indexOf("left") >= 0
    margins.top: 8
    margins.bottom: 8
    margins.left: 10
    margins.right: 10
    implicitWidth: 380
    implicitHeight: Math.max(1, col.implicitHeight)

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 8
        Repeater {
            model: win.atTop ? NotifService.popups.slice().reverse() : NotifService.popups
            NotificationCard {
                id: card
                required property var modelData
                notif: modelData
                popup: true
                Layout.fillWidth: true
                Timer {
                    // your setting wins unless "Let apps choose" is on and the app picked a time
                    readonly property int ms: Settings.notifications.appTimeouts && card.notif.expireTimeout > 0
                        ? card.notif.expireTimeout * 1000 : Settings.notifications.timeout * 1000
                    interval: Math.max(1, ms)
                    // critical pop-ups and a 0 s setting stay until you close them
                    running: ms > 0 && !card.critical && !card.hovered && !UiState.screenshotMode
                    onTriggered: NotifService.dropPopup(card.notif)
                }
            }
        }
    }
}
