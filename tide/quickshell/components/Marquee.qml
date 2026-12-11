import QtQuick
import qs.config

// Single-line text that can scroll sideways when it doesn't fit in maxWidth.
// It only animates while `scrolling` is true and the text overflows; otherwise a
// long text is cut off with "…" and nothing is redrawn (no CPU cost).
Item {
    id: root
    property string text
    property color color: Theme.text
    property int maxWidth: 260
    property bool scrolling: true
    property real speed: 35          // pixels per second
    property int pause: 1200         // ms to rest at the start of each loop
    readonly property bool overflowing: probe.implicitWidth > maxWidth
    readonly property bool moving: scrolling && overflowing && visible
    readonly property int gap: 40

    implicitWidth: Math.min(probe.implicitWidth, maxWidth)
    implicitHeight: probe.implicitHeight
    clip: true

    Label { id: probe; visible: false; text: root.text; elide: Text.ElideNone }

    Row {
        id: strip
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.gap
        Label {
            text: root.text; color: root.color
            // still: cut off with "…"; moving: full text
            width: root.moving ? implicitWidth : root.width
            elide: root.moving ? Text.ElideNone : Text.ElideRight
        }
        Label { text: root.text; color: root.color; elide: Text.ElideNone; visible: root.moving }
    }

    SequentialAnimation {
        id: scroll
        running: root.moving
        loops: Animation.Infinite
        PropertyAction { target: strip; property: "x"; value: 0 }
        PauseAnimation { duration: root.pause }
        NumberAnimation {
            target: strip; property: "x"
            from: 0; to: -(probe.implicitWidth + root.gap)
            duration: (probe.implicitWidth + root.gap) / root.speed * 1000
        }
        onRunningChanged: if (!running) strip.x = 0
    }
    // a new song starts from the beginning
    onTextChanged: { strip.x = 0; if (scroll.running) scroll.restart(); }
}
