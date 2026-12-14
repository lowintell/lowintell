import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.components

// App launcher, centred. `qs ipc call shell toggle launcher`.
//   type to search · ↑↓ pick · Enter open · Esc clear search / close
//   maths like 12*4+3 shows the answer (Enter copies it) · "shut down" (Enter twice)
//   the palette button picks the icon theme
PanelWindow {
    id: win
    readonly property bool open: UiState.panel === "launcher"

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: open || box.opacity > 0
    color: "transparent"
    WlrLayershell.namespace: "tide-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 540
    implicitHeight: Math.min(600, (screen ? screen.height : 900) - 120)

    HyprlandFocusGrab {
        active: win.open && !UiState.screenshotMode
        windows: [win]
        onCleared: if (win.open) UiState.close()
    }

    Rectangle {
        id: box
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.panel
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.8)
        opacity: win.open ? 1 : 0
        scale: win.open ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

        Loader {
            anchors.fill: parent
            anchors.margins: 14
            active: win.open
            sourceComponent: content
        }
    }

    Component {
        id: content
        ColumnLayout {
            id: page
            spacing: 10
            property string query: ""
            property bool picking: false          // icon theme row open
            property bool armed: false            // shutdown asked once
            readonly property string answer: LauncherService.calc(query)
            readonly property bool showShutdown: LauncherService.wantsShutdown(query)
            // rows: calculator answer, shutdown, then apps
            readonly property var rows: {
                const r = [];
                if (answer) r.push({ kind: "calc" });
                if (showShutdown) r.push({ kind: "shutdown" });
                for (const a of LauncherService.search(query)) r.push({ kind: "app", app: a });
                return r;
            }
            onQueryChanged: armed = false
            Component.onCompleted: { LauncherService.prepare(); search.forceActiveFocus(); }

            function activate(i) {
                const r = rows[i];
                if (!r) return;
                if (r.kind === "calc") {
                    Quickshell.execDetached(["wl-copy", answer]);
                    UiState.close();
                } else if (r.kind === "shutdown") {
                    if (armed) { UiState.close(); LauncherService.shutdown(); }
                    else { armed = true; disarm.restart(); }
                } else {
                    LauncherService.launch(r.app);
                    UiState.close();
                }
            }
            Timer { id: disarm; interval: 4000; onTriggered: page.armed = false }

            // ---- search + theme button ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: 12
                    color: Theme.card
                    border.width: 1
                    border.color: search.activeFocus ? Theme.alpha(Theme.accent, 0.7) : Theme.alpha(Theme.border, 0.6)
                    Icon { id: sIcon; icon: "search"; size: 20; color: Theme.textDim; anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter }
                    TextInput {
                        id: search
                        anchors.left: sIcon.right
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        clip: true
                        onTextChanged: { page.query = text; list.currentIndex = 0; list.positionViewAtBeginning(); }
                        Keys.onPressed: ev => {
                            if (ev.key === Qt.Key_Down || (ev.key === Qt.Key_Tab)) { list.incrementCurrentIndex(); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab) { list.decrementCurrentIndex(); ev.accepted = true; }
                            else if (ev.key === Qt.Key_PageDown) { list.currentIndex = Math.min(list.count - 1, list.currentIndex + 7); ev.accepted = true; }
                            else if (ev.key === Qt.Key_PageUp) { list.currentIndex = Math.max(0, list.currentIndex - 7); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { page.activate(list.currentIndex); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Escape) {
                                if (page.picking) page.picking = false;
                                else if (text) text = "";
                                else UiState.close();
                                ev.accepted = true;
                            }
                        }
                    }
                    Label {
                        anchors.left: search.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        color: Theme.muted
                        font.pixelSize: Theme.fontSize + 1
                        text: "Search " + LauncherService.apps.length + " apps…"
                    }
                }
                IconButton {
                    implicitWidth: 42; implicitHeight: 42; iconSize: 20
                    icon: "palette"
                    active: page.picking
                    onClicked: { page.picking = !page.picking; search.forceActiveFocus(); }
                }
            }

            // ---- icon theme picker ----
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.picking
                spacing: 6
                Label { text: "Icon theme"; color: Theme.textDim; font.pixelSize: Theme.fontSize - 2; font.bold: true; leftPadding: 4 }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        // "" = the system theme (what the rest of the shell uses)
                        model: [{ name: "", title: "System" }].concat(LauncherService.themes)
                        Rectangle {
                            required property var modelData
                            readonly property bool current: LauncherService.theme === modelData.name
                            height: 30
                            width: chip.implicitWidth + 24
                            radius: 15
                            color: current ? Theme.accent : chipHover.hovered ? Theme.alpha(Theme.text, 0.08) : Theme.card
                            border.width: 1
                            border.color: current ? Theme.accent : Theme.alpha(Theme.border, 0.6)
                            Label { id: chip; anchors.centerIn: parent; text: parent.modelData.title; color: parent.current ? Theme.accentText : Theme.text; font.pixelSize: Theme.fontSize - 1 }
                            HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: { Settings.launcher.iconTheme = parent.modelData.name; search.forceActiveFocus(); } }
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: Theme.muted
                    font.pixelSize: Theme.fontSize - 3
                    leftPadding: 4
                    text: "Apps the theme has no icon for keep their own."
                }
            }

            // ---- results ----
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 3
                model: page.rows
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                keyNavigationEnabled: false

                Label {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    color: Theme.textDim
                    text: "No apps match “" + page.query + "”"
                }

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem
                    readonly property var app: modelData.app || null
                    readonly property bool danger: modelData.kind === "shutdown" && page.armed
                    width: list.width
                    height: 54
                    radius: 12
                    color: danger ? Theme.alpha(Theme.urgent, 0.25)
                         : current ? Theme.alpha(Theme.accent, 0.18)
                         : rowHover.hovered ? Theme.alpha(Theme.text, 0.06) : "transparent"
                    border.width: current ? 1 : 0
                    border.color: danger ? Theme.urgent : Theme.alpha(Theme.accent, 0.5)

                    // icon
                    Item {
                        id: iconBox
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34
                        Image {
                            id: img
                            anchors.fill: parent
                            visible: row.app !== null && status === Image.Ready
                            source: row.app ? LauncherService.iconFor(row.app) : ""
                            sourceSize.width: 68
                            sourceSize.height: 68
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: !img.visible
                            size: 28
                            icon: row.modelData.kind === "calc" ? "calculate" : row.modelData.kind === "shutdown" ? "power_settings_new" : "apps"
                            color: row.danger ? Theme.urgent : row.modelData.kind === "app" ? Theme.muted : Theme.accent
                        }
                    }

                    ColumnLayout {
                        anchors.left: iconBox.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSize + 1
                            font.bold: row.modelData.kind === "calc"
                            color: row.danger ? Theme.urgent : Theme.text
                            text: row.modelData.kind === "calc" ? "= " + page.answer
                                : row.modelData.kind === "shutdown" ? (page.armed ? "Press Enter again to shut down" : "Shut down")
                                : row.app.name
                        }
                        Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSize - 2
                            color: Theme.textDim
                            visible: text !== ""
                            text: row.modelData.kind === "calc" ? "Enter copies the answer"
                                : row.modelData.kind === "shutdown" ? (page.armed ? "Esc or keep typing to cancel" : "Turn the laptop off")
                                : (row.app.genericName || row.app.comment || "")
                        }
                    }

                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { list.currentIndex = row.index; page.activate(row.index); } }
                }
            }
        }
    }
}
