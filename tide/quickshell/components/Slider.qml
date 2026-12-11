import QtQuick
import qs.config

// Horizontal slider, value 0..1. Emits moved(v) while dragging, scroll also works.
Item {
    id: root
    property real value: 0
    property string icon: ""
    property real step: 0.05
    signal moved(real v)
    signal iconClicked()

    implicitHeight: 32
    implicitWidth: 200

    Icon {
        id: ic
        visible: root.icon !== ""
        icon: root.icon
        size: 20
        width: visible ? 28 : 0
        anchors.verticalCenter: parent.verticalCenter
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.iconClicked() }
    }
    Rectangle {
        id: track
        anchors.left: ic.right
        anchors.leftMargin: ic.visible ? 8 : 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 8
        radius: 4
        color: Theme.overlay
        Rectangle {
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, root.value)))
            height: parent.height
            radius: 4
            color: Theme.accent
        }
        Rectangle {
            x: parent.width * Math.max(0, Math.min(1, root.value)) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: 8
            color: Theme.text
            visible: area.containsMouse || area.pressed
        }
        MouseArea {
            id: area
            anchors.fill: parent
            anchors.margins: -8
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function set(x) { root.moved(Math.max(0, Math.min(1, (x - 8) / track.width))); }
            onPressed: m => set(m.x)
            onPositionChanged: m => { if (pressed) set(m.x); }
            onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? root.step : -root.step))))
        }
    }
}
