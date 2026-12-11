import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components

// One bar per monitor. Widgets and their order come from Settings.bar.widgets.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: bar
        required property var modelData
        screen: modelData

        readonly property bool floating: Settings.bar.style === "floating"
        readonly property bool atTop: Settings.bar.position !== "bottom"
        readonly property int gap: floating ? 6 : 0

        anchors.top: atTop
        anchors.bottom: !atTop
        anchors.left: true
        anchors.right: true
        margins.top: atTop ? gap : 0
        margins.bottom: atTop ? 0 : gap
        margins.left: gap * 1.5
        margins.right: gap * 1.5
        implicitHeight: Settings.bar.height
        exclusiveZone: Settings.bar.height + gap
        color: "transparent"
        WlrLayershell.namespace: "tide-bar"
        WlrLayershell.layer: WlrLayer.Top

        Component.onCompleted: UiState.barWindows = UiState.barWindows.concat([bar])
        Component.onDestruction: UiState.barWindows = UiState.barWindows.filter(w => w !== bar)

        // "Caffeine": keeps hypridle from locking/dimming while on.
        IdleInhibitor {
            window: bar
            enabled: UiState.caffeine && bar.modelData === Quickshell.screens[0]
        }

        Rectangle {
            anchors.fill: parent
            radius: bar.floating ? Theme.radius : 0
            // glass: see-through, Hyprland blurs what's behind (layer rule in hypr/tide.lua)
            color: Theme.panel
            Behavior on color { ColorAnimation { duration: Theme.anim } }
            border.width: bar.floating ? 1 : 0
            border.color: Theme.alpha(Theme.border, 0.7)

            // room for each side: up to the centre section with a 16px gap, or up to the middle
            // when the centre is empty. Same for both sides, so neither can overlap anything.
            readonly property real sideSpace: (centerRow.width > 0 ? centerRow.x : width / 2) - 8 - 16

            function ids(section) { return Settings.bar.widgets.filter(w => w.section === section).map(w => w.id); }

            RowLayout {
                id: leftRow
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                // never run into the centre section (or past the middle if the centre is empty);
                // the window title is the widget that shrinks to make it fit
                width: Math.max(0, Math.min(implicitWidth, parent.sideSpace))
                clip: true
                spacing: 4
                Repeater { model: parent.parent.ids("left"); BarWidget { required property var modelData; kind: modelData; win: bar } }
            }
            RowLayout {
                id: centerRow
                anchors.centerIn: parent
                spacing: 4
                Repeater { model: parent.parent.ids("center"); BarWidget { required property var modelData; kind: modelData; win: bar } }
            }
            RowLayout {
                id: rightRow
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, parent.sideSpace))
                clip: true
                spacing: 4
                Repeater { model: parent.parent.ids("right"); BarWidget { required property var modelData; kind: modelData; win: bar } }
            }
        }
    }
}
