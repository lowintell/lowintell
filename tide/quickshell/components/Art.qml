import QtQuick
import Quickshell.Widgets
import qs.config

// Rounded album art with a music-note placeholder.
ClippingRectangle {
    id: root
    property string source: ""
    radius: 10
    color: Theme.overlay
    Icon {
        anchors.centerIn: parent
        icon: "music_note"
        size: Math.min(root.width, root.height) * 0.45
        color: Theme.textDim
        visible: img.status !== Image.Ready
    }
    Image {
        id: img
        anchors.fill: parent
        source: root.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: Math.ceil(root.width * 2)
        sourceSize.height: Math.ceil(root.height * 2)
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }
}
