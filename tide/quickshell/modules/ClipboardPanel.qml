import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.components

// Clipboard history (cliphist), centred on screen. `qs ipc call shell toggle clipboard`.
//   type to search · ↑↓ pick · Enter copy · Delete remove (or unpin) · Esc clear search / close
// Pinned items sit on top and survive "Clear history" (see ClipService).
// Everything inside is only loaded while it's open.
PanelWindow {
    id: win
    readonly property bool open: UiState.panel === "clipboard"

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: open || box.opacity > 0
    color: "transparent"
    WlrLayershell.namespace: "tide-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 560
    implicitHeight: Math.min(640, (screen ? screen.height : 900) - 120)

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
            property bool confirmWipe: false
            readonly property var all: ClipService.pins.map(p => Object.assign({ pinned: true, id: "pin-" + p.key }, p))
                                       .concat(ClipService.entries)
            readonly property int pinCount: ClipService.pins.length
            readonly property var shown: {
                const q = query.trim().toLowerCase();
                if (!q) return all;
                return all.filter(e => e.image ? "image picture screenshot".indexOf(q) >= 0 || q === "img"
                                               : e.text.toLowerCase().indexOf(q) >= 0);
            }
            Component.onCompleted: { ClipService.refresh(); search.forceActiveFocus(); }

            function pick(i) {
                const e = shown[i];
                if (!e) return;
                if (e.pinned) ClipService.copyPin(e); else ClipService.copy(e.id);
                UiState.close();
            }
            function removeAt(i) {
                const e = shown[i];
                if (!e) return;
                if (e.pinned) ClipService.unpin(e.key); else ClipService.remove(e.id);
                list.currentIndex = Math.min(i, shown.length - 1);
            }

            // ---- search + clear all ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 10
                    color: Theme.card
                    border.width: 1
                    border.color: search.activeFocus ? Theme.alpha(Theme.accent, 0.7) : Theme.alpha(Theme.border, 0.6)
                    Icon { id: sIcon; icon: "search"; size: 18; color: Theme.textDim; anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter }
                    TextInput {
                        id: search
                        anchors.left: sIcon.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        clip: true
                        onTextChanged: { page.query = text; list.currentIndex = 0; list.positionViewAtBeginning(); }
                        Keys.onPressed: ev => {
                            if (ev.key === Qt.Key_Down) { list.incrementCurrentIndex(); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Up) { list.decrementCurrentIndex(); ev.accepted = true; }
                            else if (ev.key === Qt.Key_PageDown) { list.currentIndex = Math.min(list.count - 1, list.currentIndex + 8); ev.accepted = true; }
                            else if (ev.key === Qt.Key_PageUp) { list.currentIndex = Math.max(0, list.currentIndex - 8); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { page.pick(list.currentIndex); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Delete) { page.removeAt(list.currentIndex); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Escape) { if (text) text = ""; else UiState.close(); ev.accepted = true; }
                        }
                    }
                    Label {
                        anchors.left: search.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        color: Theme.muted
                        text: ClipService.loading ? "Loading…" : "Search " + page.all.length + " items"
                    }
                }
                // clear all: click once to arm, again to confirm
                Rectangle {
                    implicitHeight: 38
                    implicitWidth: wipeRow.implicitWidth + 20
                    radius: 10
                    visible: ClipService.entries.length > 0 || page.confirmWipe
                    color: page.confirmWipe ? Theme.urgent : wipeHover.hovered ? Theme.alpha(Theme.text, 0.08) : Theme.card
                    border.width: 1
                    border.color: page.confirmWipe ? Theme.urgent : Theme.alpha(Theme.border, 0.6)
                    Row {
                        id: wipeRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { icon: "delete_sweep"; size: 18; color: page.confirmWipe ? Theme.bg : Theme.textDim; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: page.confirmWipe ? "Clear? Pins stay" : "Clear history"; color: page.confirmWipe ? Theme.bg : Theme.text; anchors.verticalCenter: parent.verticalCenter }
                    }
                    HoverHandler { id: wipeHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            if (page.confirmWipe) { ClipService.wipe(); page.confirmWipe = false; }
                            else { page.confirmWipe = true; disarm.restart(); }
                        }
                    }
                    Timer { id: disarm; interval: 3000; onTriggered: page.confirmWipe = false }
                }
            }

            // ---- the list ----
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: page.shown
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                keyNavigationEnabled: false
                cacheBuffer: 400

                Label {
                    anchors.centerIn: parent
                    visible: list.count === 0 && !ClipService.loading
                    color: Theme.textDim
                    text: page.query ? "Nothing matches “" + page.query + "”" : "Clipboard history is empty"
                }

                delegate: Item {
                    id: slot
                    required property var modelData
                    required property int index
                    // "Pinned" / "History" headings, only when there are pins
                    readonly property string heading: page.pinCount === 0 || page.query ? ""
                        : index === 0 && modelData.pinned ? "Pinned"
                        : !modelData.pinned && (index === 0 || page.shown[index - 1].pinned) ? "History" : ""
                    width: list.width
                    height: row.height + (heading ? 26 : 0)
                    Label {
                        visible: slot.heading !== ""
                        text: slot.heading
                        x: 6; y: 4
                        color: Theme.textDim
                        font.pixelSize: Theme.fontSize - 2
                        font.bold: true
                    }

                Rectangle {
                    id: row
                    readonly property var modelData: slot.modelData
                    readonly property int index: slot.index
                    readonly property bool current: slot.ListView.isCurrentItem
                    readonly property bool pinned: !!modelData.pinned
                    readonly property bool isPinnedSrc: !pinned && ClipService.pinnedSrc[modelData.id] !== undefined
                    width: list.width
                    anchors.bottom: parent.bottom
                    height: modelData.image ? 92 : (modelData.html ? 44 : Math.min(76, txt.implicitHeight + 22))
                    radius: 10
                    color: current ? Theme.alpha(Theme.accent, 0.18) : rowHover.hovered ? Theme.alpha(Theme.text, 0.06) : "transparent"
                    border.width: current ? 1 : 0
                    border.color: Theme.alpha(Theme.accent, 0.5)

                    Component.onCompleted: if (modelData.image && !pinned) ClipService.wantThumb(modelData.id)

                    // image preview
                    Rectangle {
                        id: frame
                        visible: row.modelData.image
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        height: 76
                        radius: 6
                        color: Theme.alpha(Theme.text, 0.05)
                        clip: true
                        Image {
                            anchors.fill: parent
                            anchors.margins: 2
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            sourceSize.height: 152
                            source: !row.modelData.image ? ""
                                : row.pinned ? "file://" + ClipService.pinDir + "/" + row.modelData.key + ".png"
                                : ClipService.thumbs[row.modelData.id] ? "file://" + ClipService.thumbDir + "/" + row.modelData.id + ".png" : ""
                            onStatusChanged: noThumb.visible = status !== Image.Ready
                        }
                        Icon { id: noThumb; anchors.centerIn: parent; icon: "image"; size: 26; color: Theme.muted }
                    }
                    Label {
                        visible: row.modelData.image
                        anchors.left: frame.right
                        anchors.leftMargin: 12
                        anchors.right: pinBtn.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Image · " + row.modelData.size + " · " + row.modelData.kb
                        color: Theme.textDim
                    }

                    // text
                    Label {
                        id: txt
                        visible: !row.modelData.image
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: pinBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.html ? "Web page snippet (image copied from Firefox)" : row.modelData.text
                        color: row.modelData.html ? Theme.textDim : Theme.text
                        font.italic: !!row.modelData.html
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    // pin / unpin: pinned ones always show it (filled), others on hover
                    IconButton {
                        id: pinBtn
                        anchors.right: del.visible ? del.left : parent.right
                        anchors.rightMargin: del.visible ? 2 : 6
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 30; implicitHeight: 30; iconSize: 18
                        icon: "keep"
                        filled: row.pinned || row.isPinnedSrc
                        iconColor: filled ? Theme.accent : Theme.text
                        opacity: filled || row.current || rowHover.hovered ? 1 : 0
                        onClicked: {
                            if (row.pinned) ClipService.unpin(row.modelData.key);
                            else if (row.isPinnedSrc) ClipService.unpin(ClipService.pinnedSrc[row.modelData.id]);
                            else ClipService.pin(row.modelData);
                        }
                    }
                    IconButton {
                        id: del
                        visible: !row.pinned           // pinned ones are removed with the pin button
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 30; implicitHeight: 30; iconSize: 18
                        icon: "close"
                        opacity: row.current || rowHover.hovered ? 1 : 0
                        onClicked: page.removeAt(row.index)
                    }

                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: page.pick(row.index) }
                }
                }
            }

            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                color: Theme.muted
                font.pixelSize: Theme.fontSize - 2
                text: "Enter copy, then Ctrl+V  ·  pin keeps it  ·  Del remove  ·  Esc close"
            }
        }
    }
}
