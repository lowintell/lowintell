import QtQuick
import qs.config
import qs.components

// - value + for integers / decimals
Row {
    id: root
    property real value
    property real from: 0
    property real to: 100
    property real step: 1
    property int decimals: 0
    property string suffix: ""
    signal changed(real v)
    spacing: 4
    IconButton { icon: "remove"; implicitWidth: 28; implicitHeight: 28; onClicked: root.changed(Math.max(root.from, +(root.value - root.step).toFixed(3))) }
    Label {
        width: 64
        height: 28
        horizontalAlignment: Text.AlignHCenter
        text: root.value.toFixed(root.decimals) + root.suffix
    }
    IconButton { icon: "add"; implicitWidth: 28; implicitHeight: 28; onClicked: root.changed(Math.min(root.to, +(root.value + root.step).toFixed(3))) }
}
