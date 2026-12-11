import QtQuick
import QtQuick.Layouts
import qs.config

// Pick one of several options. options: ["a","b"] or [{value, label}]
Rectangle {
    id: root
    property var options: []
    property var current
    signal picked(var value)

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 6
    radius: height / 2
    color: Theme.overlay

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2
        Repeater {
            model: root.options
            Rectangle {
                id: seg
                required property var modelData
                readonly property var value: typeof modelData === "object" ? modelData.value : modelData
                readonly property bool sel: value === root.current
                Layout.fillHeight: true
                Layout.fillWidth: true
                implicitWidth: lbl.implicitWidth + 20
                radius: height / 2
                color: sel ? Theme.accent : hover.containsMouse ? Theme.alpha(Theme.text, 0.08) : "transparent"
                Label {
                    id: lbl
                    anchors.centerIn: parent
                    text: typeof seg.modelData === "object" ? seg.modelData.label : seg.modelData
                    color: seg.sel ? Theme.accentText : Theme.text
                    font.pixelSize: Theme.fontSize - 1
                }
                MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(seg.value) }
            }
        }
    }
}
