import QtQuick
import QtQuick.Layouts
import qs.config

// HSV colour picker: saturation/brightness square, hue strip, hex field.
// Set `color` to load a colour; listen to picked(hex) for changes.
ColumnLayout {
    id: root
    property color color: "#8891b5"
    signal picked(string hex)
    spacing: 10

    property real h: 0
    property real s: 0
    property real v: 0
    property bool editing: false

    function load(c) {
        if (editing) return;
        const hue = c.hsvHue;
        if (hue >= 0) h = hue;          // grey has no hue: keep the old one
        s = c.hsvSaturation;
        v = c.hsvValue;
    }
    onColorChanged: load(color)
    Component.onCompleted: load(color)

    function hex(c) {
        const f = x => Math.round(x * 255).toString(16).padStart(2, "0");
        return "#" + f(c.r) + f(c.g) + f(c.b);
    }
    function emit() { picked(hex(Qt.hsva(h, s, v, 1))); }

    // saturation (left -> right) / brightness (top -> bottom)
    Rectangle {
        id: sv
        Layout.fillWidth: true
        implicitHeight: 150
        radius: 8
        color: Qt.hsva(root.h, 1, 1, 1)
        Rectangle {
            anchors.fill: parent
            radius: 8
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ffffffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: 8
            gradient: Gradient {
                GradientStop { position: 0; color: "#00000000" }
                GradientStop { position: 1; color: "#ff000000" }
            }
        }
        Rectangle {
            x: root.s * sv.width - width / 2
            y: (1 - root.v) * sv.height - height / 2
            width: 16; height: 16; radius: 8
            color: Qt.hsva(root.h, root.s, root.v, 1)
            border.width: 2
            border.color: root.v > 0.5 ? "#000000" : "#ffffff"
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrossCursor
            function set(m) {
                root.s = Math.max(0, Math.min(1, m.x / sv.width));
                root.v = Math.max(0, Math.min(1, 1 - m.y / sv.height));
                root.emit();
            }
            onPressed: m => { root.editing = true; set(m); }
            onPositionChanged: m => { if (pressed) set(m); }
            onReleased: root.editing = false
        }
    }

    // hue
    Rectangle {
        id: hueBar
        Layout.fillWidth: true
        implicitHeight: 16
        radius: 8
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0 / 6; color: "#ff0000" }
            GradientStop { position: 1 / 6; color: "#ffff00" }
            GradientStop { position: 2 / 6; color: "#00ff00" }
            GradientStop { position: 3 / 6; color: "#00ffff" }
            GradientStop { position: 4 / 6; color: "#0000ff" }
            GradientStop { position: 5 / 6; color: "#ff00ff" }
            GradientStop { position: 6 / 6; color: "#ff0000" }
        }
        Rectangle {
            x: root.h * hueBar.width - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 8; height: 22; radius: 4
            color: "#ffffff"
            border.width: 1
            border.color: "#000000"
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            function set(m) { root.h = Math.max(0, Math.min(0.999, (m.x - 4) / hueBar.width)); root.emit(); }
            onPressed: m => { root.editing = true; set(m); }
            onPositionChanged: m => { if (pressed) set(m); }
            onReleased: root.editing = false
        }
    }

    // hex entry + preview
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            implicitWidth: 32; implicitHeight: 32; radius: 8
            color: Qt.hsva(root.h, root.s, root.v, 1)
            border.width: 1
            border.color: Theme.border
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 8
            color: Theme.overlay
            border.width: 1
            border.color: hexIn.activeFocus ? Theme.accent : Theme.border
            TextInput {
                id: hexIn
                anchors.fill: parent
                anchors.leftMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                text: root.hex(Qt.hsva(root.h, root.s, root.v, 1))
                maximumLength: 7
                selectByMouse: true
                onEditingFinished: {
                    const m = text.match(/^#?([0-9a-fA-F]{6})$/);
                    if (m) root.picked("#" + m[1].toLowerCase());
                }
            }
        }
    }
}
