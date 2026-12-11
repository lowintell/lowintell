import QtQuick
import qs.config
import qs.services
import qs.components

// Now playing. Click: media panel. Middle click: play/pause. Scroll: next/previous.
Pill {
    id: pill
    property int textWidth: 260
    visible: MediaService.active
    highlighted: UiState.panel === "media"
    onClicked: m => m.button === Qt.MiddleButton ? MediaService.toggle() : UiState.toggle("media")
    onWheel: w => w.angleDelta.y > 0 ? MediaService.previous() : MediaService.next()
    Row {
        height: parent.height
        spacing: 6
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            icon: MediaService.playing ? "graphic_eq" : "music_note"
            color: Theme.accent
        }
        Marquee {
            anchors.verticalCenter: parent.verticalCenter
            maxWidth: textWidth
            scrolling: Settings.bar.songScroll === "always" || (Settings.bar.songScroll === "hover" && pill.hovered)
            text: MediaService.title + (MediaService.artist ? "  ·  " + MediaService.artist : "")
        }
    }
}
