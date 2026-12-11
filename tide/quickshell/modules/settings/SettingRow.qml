import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// "Label ............ control" row for the settings window.
RowLayout {
    id: root
    property string label
    property string hint: ""
    default property alias control: slot.data
    Layout.fillWidth: true
    spacing: 16
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1
        Label { Layout.fillWidth: true; text: root.label }
        Label { Layout.fillWidth: true; text: root.hint; visible: text !== ""; color: Theme.textDim; font.pixelSize: Theme.fontSize - 2; wrapMode: Text.Wrap }
    }
    Item {
        id: slot
        implicitWidth: childrenRect.width
        implicitHeight: Math.max(30, childrenRect.height)
    }
}
