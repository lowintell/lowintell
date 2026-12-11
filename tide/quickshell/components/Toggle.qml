import QtQuick
import qs.config

// On/off switch.
Rectangle {
    id: root
    property bool checked: false
    signal toggled(bool value)

    implicitWidth: 42
    implicitHeight: 24
    radius: height / 2
    color: checked ? Theme.accent : Theme.overlay
    border.color: checked ? Theme.accent : Theme.border
    Behavior on color { ColorAnimation { duration: Theme.anim } }

    Rectangle {
        width: 18; height: 18; radius: 9
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        color: root.checked ? Theme.accentText : Theme.textDim
        Behavior on x { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
