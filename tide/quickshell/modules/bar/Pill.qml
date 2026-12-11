import QtQuick
import qs.config

// Hoverable bar item. Put a Row (or anything with implicit size) inside.
Rectangle {
    id: root
    default property alias content: inner.data
    property bool highlighted: false
    readonly property bool hovered: area.containsMouse
    signal clicked(var mouse)
    signal wheel(var wheel)

    implicitWidth: inner.childrenRect.width + 16
    implicitHeight: Settings.bar.height - 10
    radius: height / 2
    color: highlighted ? Theme.accentSoft : area.containsMouse ? Theme.alpha(Theme.text, 0.08) : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.anim } }

    Item {
        id: inner
        x: 8
        width: childrenRect.width
        height: parent.height
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => root.clicked(m)
        onWheel: w => root.wheel(w)
    }
}
