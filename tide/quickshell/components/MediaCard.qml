import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

// Art + title/artist + progress + controls. Used in the media panel and the lockscreen.
ColumnLayout {
    id: root
    property int artSize: 96
    property bool showProgress: true
    spacing: 12

    Component.onCompleted: if (showProgress) MediaService.progressViewers++
    Component.onDestruction: if (showProgress) MediaService.progressViewers--

    RowLayout {
        spacing: 14
        Layout.fillWidth: true
        Art {
            source: MediaService.art
            Layout.preferredWidth: root.artSize
            Layout.preferredHeight: root.artSize
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                Layout.fillWidth: true
                text: MediaService.active ? MediaService.title : "Nothing playing"
                font.pixelSize: Theme.fontSize + 3
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                text: MediaService.artist
                color: Theme.textDim
                visible: text !== ""
            }
            Label {
                Layout.fillWidth: true
                text: MediaService.identity
                color: Theme.muted
                font.pixelSize: Theme.fontSize - 2
                visible: text !== ""
            }
            RowLayout {
                spacing: 4
                Layout.topMargin: 4
                IconButton { icon: "skip_previous"; enabled: MediaService.canPrev; onClicked: MediaService.previous() }
                IconButton {
                    icon: MediaService.playing ? "pause" : "play_arrow"
                    filled: true
                    active: true
                    implicitWidth: 38; implicitHeight: 38; iconSize: 22
                    enabled: MediaService.active
                    onClicked: MediaService.toggle()
                }
                IconButton { icon: "skip_next"; enabled: MediaService.canNext; onClicked: MediaService.next() }
                IconButton {
                    icon: "swap_horiz"
                    visible: MediaService.players.length > 1
                    onClicked: MediaService.cycle()
                }
            }
        }
    }

    ColumnLayout {
        visible: root.showProgress && MediaService.length > 0
        Layout.fillWidth: true
        spacing: 2
        Slider {
            Layout.fillWidth: true
            implicitHeight: 18
            value: MediaService.length > 0 ? MediaService.position / MediaService.length : 0
            enabled: MediaService.canSeek
            onMoved: v => MediaService.seek(v * MediaService.length)
        }
        RowLayout {
            Layout.fillWidth: true
            Label { text: MediaService.fmt(MediaService.position); color: Theme.textDim; font.pixelSize: Theme.fontSize - 2 }
            Item { Layout.fillWidth: true }
            Label { text: MediaService.fmt(MediaService.length); color: Theme.textDim; font.pixelSize: Theme.fontSize - 2 }
        }
    }
}
