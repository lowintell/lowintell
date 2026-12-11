import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.config
import qs.services

// One notification: icon/image, app, summary, body, actions.
Rectangle {
    id: root
    required property var notif
    property bool popup: false
    readonly property bool critical: notif && notif.urgency === NotificationUrgency.Critical
    readonly property string image: notif ? (notif.image || "") : ""
    readonly property string appIcon: notif && notif.appIcon ? (notif.appIcon.startsWith("/") || notif.appIcon.indexOf("://") > 0 ? notif.appIcon : Quickshell.iconPath(notif.appIcon, true)) : ""
    property alias hovered: hover.containsMouse

    implicitHeight: col.implicitHeight + 24
    radius: Theme.radius - 4
    color: popup ? Theme.panel : Theme.card
    border.width: 1
    border.color: critical ? Theme.urgent : Theme.alpha(Theme.border, 0.6)

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => {
            if (m.button === Qt.MiddleButton) { NotifService.dismiss(root.notif); return; }
            const def = root.notif.actions.find(a => a.identifier === "default");
            if (def) def.invoke();
            else if (root.popup) NotifService.dropPopup(root.notif);
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        RowLayout {
            spacing: 10
            Layout.fillWidth: true

            ClippingRectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignTop
                radius: 8
                color: Theme.overlay
                Image {
                    id: pic
                    anchors.fill: parent
                    source: root.image || root.appIcon
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 80; sourceSize.height: 80
                    asynchronous: true
                }
                Icon { anchors.centerIn: parent; icon: "notifications"; visible: pic.status !== Image.Ready; color: Theme.textDim }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: root.notif ? root.notif.appName : ""
                        color: Theme.textDim
                        font.pixelSize: Theme.fontSize - 2
                    }
                    Label {
                        text: root.notif ? NotifService.timeFor(root.notif) : ""
                        color: Theme.muted
                        font.pixelSize: Theme.fontSize - 2
                    }
                    IconButton {
                        implicitWidth: 22; implicitHeight: 22; iconSize: 15
                        icon: "close"
                        onClicked: NotifService.dismiss(root.notif)
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: root.notif ? root.notif.summary : ""
                    font.bold: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Label {
                    Layout.fillWidth: true
                    text: root.notif ? root.notif.body : ""
                    textFormat: Text.StyledText
                    color: Theme.textDim
                    wrapMode: Text.Wrap
                    maximumLineCount: root.popup ? 4 : 8
                    visible: text !== ""
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: actionRepeater.count > 0
            Repeater {
                id: actionRepeater
                model: root.notif ? root.notif.actions.filter(a => a.identifier !== "default") : []
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 8
                    color: actHover.containsMouse ? Theme.accentSoft : Theme.overlay
                    Label { anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: Theme.fontSize - 1 }
                    MouseArea { id: actHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.invoke() }
                }
            }
        }
    }
}
