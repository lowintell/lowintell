import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services

// Circular album art that spins while music plays, with the cava spectrum
// drawn as a ring of bars around it.
Item {
    id: root
    property real artSize: 170
    property bool active: true    // set false while the panel is closed so nothing animates
    property real ring: 46        // longest bar
    readonly property var values: CavaService.values
    readonly property int count: values.length
    readonly property real gap: 6
    readonly property real inner: artSize / 2 + gap     // where the bars start

    implicitWidth: artSize + (ring + gap) * 2
    implicitHeight: implicitWidth

    // ---- spectrum ring ----
    Item {
        anchors.fill: parent
        visible: Settings.media.visualizer
        Repeater {
            model: root.count
            Rectangle {
                id: bar
                required property int index
                readonly property real v: Math.min(1, root.values[index] || 0)
                width: Math.max(2, Math.min(6, 2 * Math.PI * root.inner / root.count * 0.55))
                height: 3 + v * root.ring
                radius: width / 2
                antialiasing: true
                x: root.width / 2 - width / 2
                y: root.height / 2 - root.inner - height
                color: Qt.rgba(Theme.accent.r * (1 - v) + Theme.tertiary.r * v,
                               Theme.accent.g * (1 - v) + Theme.tertiary.g * v,
                               Theme.accent.b * (1 - v) + Theme.tertiary.b * v,
                               0.45 + v * 0.55)
                transform: Rotation {
                    origin.x: bar.width / 2
                    origin.y: root.height / 2 - bar.y
                    angle: bar.index * 360 / root.count
                }
            }
        }
    }

    // soft glow behind the disc
    Rectangle {
        anchors.centerIn: parent
        width: root.artSize + 4
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.alpha(Theme.accent, 0.35)
    }

    // ---- the disc ----
    ClippingRectangle {
        id: disc
        anchors.centerIn: parent
        width: root.artSize
        height: width
        radius: width / 2
        color: Theme.overlay

        Icon {
            anchors.centerIn: parent
            icon: "album"
            size: root.artSize * 0.45
            color: Theme.textDim
            visible: img.status !== Image.Ready
        }
        Image {
            id: img
            anchors.fill: parent
            source: MediaService.art
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize.width: Math.ceil(root.artSize * 1.5)
            sourceSize.height: Math.ceil(root.artSize * 1.5)
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        // keep the spun disc as one texture, so turning it doesn't redraw the image
        layer.enabled: Settings.media.rotateArt
        layer.smooth: true
    }

    // ---- spinning ----
    // One turn per 24 s. Instead of its own 60 fps animation, the disc steps whenever the
    // visualizer draws a frame (or on a 30 fps timer without it), so the panel redraws
    // once per frame instead of twice. The step is based on elapsed time, so speed stays even.
    readonly property bool spinning: root.active && Settings.media.rotateArt && MediaService.playing
    property double lastStep: 0
    function step() {
        const now = Date.now();
        if (lastStep > 0) disc.rotation = (disc.rotation + (now - lastStep) * 360 / 24000) % 360;
        lastStep = now;
    }
    onSpinningChanged: lastStep = 0
    Connections {
        target: CavaService
        enabled: root.spinning && CavaService.running
        function onFrame() { root.step(); }
    }
    Timer {
        interval: 33
        repeat: true
        running: root.spinning && !CavaService.running
        onTriggered: root.step()
    }

    // spindle hole, like a record
    Rectangle {
        anchors.centerIn: parent
        width: Math.max(10, root.artSize * 0.08)
        height: width
        radius: width / 2
        color: Theme.bg
        border.width: 2
        border.color: Theme.alpha(Theme.text, 0.25)
        visible: Settings.media.rotateArt
    }
}
