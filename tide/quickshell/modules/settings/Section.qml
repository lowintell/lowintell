import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// A titled card that stacks settings rows.
Card {
    id: root
    property string title
    default property alias rows: col.data
    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 28
    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 12
        Label { text: root.title; font.bold: true; color: Theme.accent; visible: root.title !== "" }
    }
}
