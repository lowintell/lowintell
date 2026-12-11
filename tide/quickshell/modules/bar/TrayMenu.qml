import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.components

// Tray right-click menu drawn by the shell (instead of Qt's plain menu), so it
// matches the bar: same glass/solid background, colours, font and radius.
// Submenus open in place with a back row.
PanelWindow {
    id: popup
    property var trayItem: null
    property var barWindow: null     // the bar this menu drops out of
    property real slotX: 0           // tray icon centre, in the bar's coordinates
    property var stack: []          // submenu entries we've walked into
    readonly property var current: stack.length ? stack[stack.length - 1] : (trayItem ? trayItem.menu : null)
    readonly property bool atTop: Settings.bar.position !== "bottom"

    // a layer-shell surface (like the other panels) so a click anywhere else closes it
    property bool open: false
    // stay mapped until the fade-out finishes
    visible: open || box.opacity > 0
    screen: barWindow ? barWindow.screen : null
    color: "transparent"
    WlrLayershell.namespace: "tide-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    anchors.top: atTop
    anchors.bottom: !atTop
    anchors.left: true
    margins.top: 6
    margins.bottom: 6
    margins.left: Math.max(8, Math.min(slotX - implicitWidth / 2, (screen ? screen.width : 1920) - implicitWidth - 8))
    implicitWidth: 250
    implicitHeight: Math.min(body.implicitHeight + 12, 600)

    function openFor(item, slot, win) {
        if (open && trayItem === item) { close(); return; }
        trayItem = item;
        stack = [];
        barWindow = win;
        slotX = slot.mapToItem(null, slot.width / 2, 0).x;
        open = true;
    }
    function close() { open = false; }
    function clean(t) { return String(t || "").replace(/_(?!_)/g, "").replace(/__/g, "_"); }

    QsMenuOpener { id: opener; menu: popup.current }

    HyprlandFocusGrab {
        active: popup.open && !UiState.screenshotMode
        windows: [popup].concat(UiState.barWindows)   // clicking the bar (e.g. the same icon) toggles instead
        onCleared: popup.close()
    }

    Rectangle {
        id: box
        anchors.fill: parent
        opacity: popup.open ? 1 : 0
        transform: Translate { y: popup.open ? 0 : (popup.atTop ? -10 : 10); Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        onOpacityChanged: if (opacity === 0 && !popup.open) popup.stack = []   // reset submenus once hidden
        radius: Theme.radius - 2
        color: Theme.panel
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.8)

        Flickable {
            anchors.fill: parent
            anchors.margins: 6
            contentHeight: body.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: body
                width: parent.width
                focus: popup.open
                Keys.onEscapePressed: popup.close()
                spacing: 1

                // back row inside a submenu
                Rectangle {
                    visible: popup.stack.length > 0
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 8
                    color: backHover.containsMouse ? Theme.alpha(Theme.text, 0.08) : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        spacing: 8
                        Icon { icon: "chevron_left"; size: 18; color: Theme.textDim }
                        Label { text: "Back"; color: Theme.textDim; Layout.fillWidth: true }
                    }
                    MouseArea {
                        id: backHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.stack = popup.stack.slice(0, -1)
                    }
                }

                Repeater {
                    model: opener.children
                    Item {
                        id: row
                        required property var modelData
                        readonly property var e: modelData
                        Layout.fillWidth: true
                        implicitHeight: e.isSeparator ? 9 : 32

                        Rectangle {   // separator
                            visible: row.e.isSeparator
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            color: Theme.alpha(Theme.border, 0.8)
                        }

                        Rectangle {
                            visible: !row.e.isSeparator
                            anchors.fill: parent
                            radius: 8
                            color: hover.containsMouse && row.e.enabled ? Theme.accentSoft : "transparent"
                            opacity: row.e.enabled ? 1 : 0.45
                            readonly property color fg: hover.containsMouse && row.e.enabled ? Theme.accentSoftText : Theme.text

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                // checkbox / radio state
                                Icon {
                                    visible: row.e.buttonType !== QsMenuButtonType.None
                                    size: 18
                                    color: parent.parent.fg
                                    icon: row.e.buttonType === QsMenuButtonType.RadioButton
                                        ? (row.e.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked")
                                        : (row.e.checkState === Qt.Checked ? "check_box" : "check_box_outline_blank")
                                }
                                IconImage {
                                    visible: row.e.icon !== "" && row.e.buttonType === QsMenuButtonType.None
                                    source: row.e.icon
                                    implicitSize: 16
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: popup.clean(row.e.text)
                                    color: parent.parent.fg
                                }
                                Icon { visible: row.e.hasChildren; icon: "chevron_right"; size: 18; color: Theme.textDim }
                            }
                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: row.e.enabled
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (row.e.hasChildren) { popup.stack = popup.stack.concat([row.e]); return; }
                                    row.e.triggered();
                                    popup.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
