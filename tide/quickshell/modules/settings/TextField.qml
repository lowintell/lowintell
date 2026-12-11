import QtQuick
import qs.config
import qs.components

// Single-line text box; commits on Enter or when focus leaves.
Rectangle {
    id: root
    property string value
    signal committed(string text)
    implicitWidth: 260
    implicitHeight: 32
    radius: 8
    color: Theme.overlay
    border.width: 1
    border.color: input.activeFocus ? Theme.accent : Theme.border
    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        text: root.value
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.accentText
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        clip: true
        onAccepted: root.committed(text)
        onActiveFocusChanged: if (!activeFocus && text !== root.value) root.committed(text)
    }
}
