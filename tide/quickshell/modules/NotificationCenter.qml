import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

Popout {
    name: "notifications"
    align: "right"
    contentWidth: 400
    contentHeight: 560

    ColumnLayout {
        width: parent.width
        height: parent.height
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Label { text: "Notifications"; font.pixelSize: Theme.fontSize + 3; font.bold: true; Layout.fillWidth: true }
            IconButton { icon: NotifService.dnd ? "notifications_off" : "notifications"; active: NotifService.dnd; onClicked: NotifService.toggleDnd() }
            IconButton { icon: "delete_sweep"; enabled: NotifService.count > 0; onClicked: NotifService.clearAll() }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: NotifService.history
            boundsBehavior: Flickable.StopAtBounds
            delegate: NotificationCard {
                required property var modelData
                notif: modelData
                width: list.width
            }
            Label {
                anchors.centerIn: parent
                visible: list.count === 0
                text: NotifService.dnd ? "Do not disturb is on" : "All caught up"
                color: Theme.textDim
            }
        }
    }
}
