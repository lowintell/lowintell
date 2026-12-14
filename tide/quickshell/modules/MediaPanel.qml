import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Now playing: spinning circular art inside a cava spectrum ring,
// then title, controls and progress.
Popout {
    name: "media"
    // opens under wherever the song is shown in the bar
    align: { const s = Settings.widgetSection("media"); return s === "left" ? "left" : s === "right" ? "right" : "center"; }
    contentWidth: 400
    contentHeight: col.implicitHeight + 32

    // equalizer (Firefox only), top-right corner
    IconButton {
        z: 2
        anchors.top: parent.top
        anchors.right: parent.right
        implicitWidth: 32; implicitHeight: 32
        icon: "equalizer"
        active: Settings.media.eqEnabled
        onClicked: UiState.open("equalizer")
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 10

        VinylArt {
            active: UiState.panel === "media"
            Layout.alignment: Qt.AlignHCenter
            artSize: 176
            ring: 50
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: MediaService.active ? MediaService.title : "Nothing playing"
                font.pixelSize: Theme.fontSize + 3
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: MediaService.active ? MediaService.artist : "Start something in Firefox and it shows up here."
                color: Theme.textDim
                visible: text !== ""
                wrapMode: MediaService.active ? Text.NoWrap : Text.Wrap
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10
            IconButton { icon: "skip_previous"; implicitWidth: 38; implicitHeight: 38; iconSize: 22; enabled: MediaService.canPrev; onClicked: MediaService.previous() }
            IconButton {
                icon: MediaService.playing ? "pause" : "play_arrow"
                filled: true
                active: true
                implicitWidth: 48; implicitHeight: 48; iconSize: 28
                enabled: MediaService.active
                onClicked: MediaService.toggle()
            }
            IconButton { icon: "skip_next"; implicitWidth: 38; implicitHeight: 38; iconSize: 22; enabled: MediaService.canNext; onClicked: MediaService.next() }
        }

        // progress (MediaCard's progress bar logic, without its art)
        ColumnLayout {
            id: progress
            visible: MediaService.length > 0
            Layout.fillWidth: true
            spacing: 2
            // only count as a viewer while the panel is open
            readonly property bool watching: UiState.panel === "media"
            onWatchingChanged: MediaService.progressViewers += watching ? 1 : -1
            Component.onCompleted: if (watching) MediaService.progressViewers++
            Component.onDestruction: if (watching) MediaService.progressViewers--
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
                Label {
                    text: MediaService.identity
                    color: Theme.muted
                    font.pixelSize: Theme.fontSize - 2
                    MouseArea { anchors.fill: parent; enabled: MediaService.players.length > 1; cursorShape: Qt.PointingHandCursor; onClicked: MediaService.cycle() }
                }
                Item { Layout.fillWidth: true }
                Label { text: MediaService.fmt(MediaService.length); color: Theme.textDim; font.pixelSize: Theme.fontSize - 2 }
            }
        }
    }
}
