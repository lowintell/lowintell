import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.components

Label {
    readonly property var tl: Hyprland.activeToplevel
    text: tl && tl.title ? tl.title : ""
    visible: text !== ""
    color: Theme.textDim
    leftPadding: 6
}
