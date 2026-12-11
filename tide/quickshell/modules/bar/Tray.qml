import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.config

// System tray. Left click: activate (or menu if the app only has a menu). Right click: menu.
Row {
    id: root
    property var win
    spacing: 2

    TrayMenu { id: menu }

    // qs ipc call tray menu 0   (open the menu of the first tray icon; first monitor only)
    IpcHandler {
        target: "tray"
        enabled: root.win && root.win.screen === Quickshell.screens[0]
        function menu(index: int): void {
            const slot = icons.itemAt(index);
            if (slot && slot.modelData.hasMenu) menu.openFor(slot.modelData, slot, root.win);
        }
        function list(): string { return SystemTray.items.values.map((x, i) => i + ": " + (x.title || x.id)).join("\n"); }
    }
    Repeater {
        id: icons
        model: SystemTray.items
        Rectangle {
            id: slot
            required property var modelData
            width: Settings.bar.height - 10
            height: width
            radius: width / 2
            color: area.containsMouse ? Theme.alpha(Theme.text, 0.08) : "transparent"
            IconImage {
                anchors.centerIn: parent
                implicitSize: 18
                source: slot.modelData.icon
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: m => {
                    const it = slot.modelData;
                    if (m.button === Qt.MiddleButton) { it.secondaryActivate(); return; }
                    if (m.button === Qt.RightButton || it.onlyMenu) {
                        if (it.hasMenu) menu.openFor(it, slot, root.win);   // themed menu, see TrayMenu.qml
                        return;
                    }
                    it.activate();
                }
                onWheel: w => slot.modelData.scroll(w.angleDelta.y, false)
            }
        }
    }
}
