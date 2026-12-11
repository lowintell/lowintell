import QtQuick

// A row of colour dots showing a palette.
Row {
    id: root
    property var pal
    property int size: 18
    spacing: 4
    Repeater {
        model: root.pal ? [root.pal.accent, root.pal.secondary, root.pal.tertiary, root.pal.surfaceHi, root.pal.text, root.pal.urgent] : []
        Rectangle { required property string modelData; width: root.size; height: root.size; radius: root.size / 2; color: modelData; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12) }
    }
}
