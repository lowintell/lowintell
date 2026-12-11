import QtQuick
import qs.config

// Material Symbols Rounded glyph by name, e.g. Icon { icon: "volume_up" }
Text {
    property string icon: ""
    property int size: 18
    property bool filled: false
    text: icon
    color: Theme.text
    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({ "FILL": filled ? 1 : 0, "wght": 450, "opsz": 24 })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
