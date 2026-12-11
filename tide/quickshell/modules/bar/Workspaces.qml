import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.components

// Workspace dots. Uses the Lua dispatcher syntax Hyprland 0.57 requires.
Rectangle {
    id: root
    readonly property var wss: Hyprland.workspaces.values
    readonly property int focused: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property var ids: {
        const set = [];
        const n = Settings.bar.workspaces;
        for (let i = 1; i <= n; i++)
            if (Settings.bar.showEmptyWorkspaces || i === focused || occupied(i)) set.push(i);
        wss.forEach(w => { if (w.id > 0 && set.indexOf(w.id) < 0) set.push(w.id); });
        return set.sort((a, b) => a - b);
    }
    function occupied(id) {
        const w = wss.find(x => x.id === id);
        return w ? w.toplevels.values.length > 0 : false;
    }
    function go(id) { Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })"); }

    implicitWidth: row.implicitWidth + 12
    implicitHeight: Settings.bar.height - 10
    radius: height / 2
    color: Theme.alpha(Theme.surfaceHi, 0.5)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Repeater {
            model: root.ids
            Rectangle {
                required property int modelData
                readonly property bool active: modelData === root.focused
                readonly property bool used: root.occupied(modelData)
                anchors.verticalCenter: parent.verticalCenter
                width: active ? 26 : 12
                height: 12
                radius: 6
                color: active ? Theme.accent : used ? Theme.textDim : Theme.alpha(Theme.textDim, 0.3)
                Behavior on width { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Theme.anim } }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.go(parent.modelData)
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: w => Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + (w.angleDelta.y > 0 ? "e-1" : "e+1") + "\" })")
    }
}
