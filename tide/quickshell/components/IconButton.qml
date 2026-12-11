import QtQuick
import qs.config

// Round hover button with an icon.
Rectangle {
    id: root
    property alias icon: glyph.icon
    property alias iconSize: glyph.size
    property alias filled: glyph.filled
    property color iconColor: Theme.text
    property bool active: false
    signal clicked(var mouse)

    implicitWidth: 32
    implicitHeight: 32
    radius: height / 2
    opacity: enabled ? 1 : 0.4
    color: active ? Theme.accent : mouse.containsMouse ? Theme.alpha(Theme.text, 0.10) : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.anim } }

    Icon {
        id: glyph
        anchors.centerIn: parent
        color: root.active ? Theme.accentText : root.iconColor
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => root.clicked(m)
    }
}
