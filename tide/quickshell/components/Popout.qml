import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config

// A panel that drops out of the bar. Opens when UiState.panel === name.
// Closes on Escape or a click anywhere outside it (and outside the bars).
PanelWindow {
    id: win
    property string name
    property string align: "right"     // left | center | right
    default property alias content: body.data
    property int contentWidth: 380
    property int contentHeight: body.childrenRect.height + 32
    readonly property bool open: UiState.panel === name
    readonly property bool atTop: Settings.bar.position !== "bottom"

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: open || box.opacity > 0
    color: "transparent"
    WlrLayershell.namespace: "tide-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0

    anchors.top: atTop
    anchors.bottom: !atTop
    anchors.left: align === "left"
    anchors.right: align === "right"
    margins.top: 6
    margins.bottom: 6
    margins.left: 8
    margins.right: 8
    implicitWidth: contentWidth
    // Height changes (e.g. quick settings -> Wi-Fi) animate the box inside the window, not the
    // window itself: the window resizes at most once per change (up front when growing, at the
    // end when shrinking), because resizing a layer surface every frame makes the edges jitter.
    readonly property real targetHeight: Math.min(contentHeight, (screen ? screen.height : 900) * 0.8)
    property real shownHeight: targetHeight
    Behavior on shownHeight {
        enabled: win.open && box.opacity > 0.99
        NumberAnimation { duration: Theme.anim * 1.3; easing.type: Easing.OutCubic }
    }
    // While open, the window only ever grows (to the tallest view shown), so switching views
    // never resizes it. The see-through part below the box is cut out with `mask`, so clicks
    // there go to whatever is underneath. It shrinks back once the panel has closed.
    property real windowHeight: targetHeight
    onTargetHeightChanged: windowHeight = Math.max(windowHeight, targetHeight)
    onVisibleChanged: if (!visible) windowHeight = targetHeight
    implicitHeight: Math.ceil(windowHeight)
    // Clicks only count on the box. The mask follows `hitArea`, an invisible copy of the box's
    // shape that never slides: a mask taken from the box itself was measured mid-animation and
    // stayed offset, so part of the panel counted as "outside".
    mask: Region { item: hitArea }
    Item {
        id: hitArea
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: win.atTop ? parent.top : undefined
        anchors.bottom: win.atTop ? undefined : parent.bottom
        height: win.shownHeight
    }

    HyprlandFocusGrab {
        active: win.open && !UiState.screenshotMode
        windows: [win].concat(UiState.barWindows)
        onCleared: if (win.open) UiState.close()
    }

    Rectangle {
        id: box
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: win.atTop ? parent.top : undefined
        anchors.bottom: win.atTop ? undefined : parent.bottom
        height: win.shownHeight
        clip: true
        radius: Theme.radius
        color: Theme.panel
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.8)
        opacity: win.open ? 1 : 0
        transform: Translate { y: win.open ? 0 : (win.atTop ? -12 : 12); Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }

        Item {
            id: body
            anchors.fill: parent
            anchors.margins: 16
            focus: win.open
            Keys.onEscapePressed: UiState.close()
        }
    }
}
