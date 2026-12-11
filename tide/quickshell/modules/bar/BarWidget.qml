import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

// Picks the widget component by name.
Loader {
    id: root
    property string kind
    property var win
    Layout.alignment: Qt.AlignVCenter
    // Media set to "left" (with the window title also on the left): the song takes the
    // window title's place while something is playing, and the title comes back when it stops.
    readonly property bool mediaTakesTitle: Settings.modules.media
        && Settings.widgetSection("media") === "left" && Settings.widgetSection("window") === "left"
    readonly property bool showsSong: kind === "window" && mediaTakesTitle && MediaService.active
    // the window title is the one widget that gives way: it shrinks (with "…") when space runs out
    readonly property bool stretchy: kind === "window" && !showsSong
    Layout.fillWidth: stretchy
    Layout.minimumWidth: stretchy ? 0 : -1
    Layout.preferredWidth: stretchy && item ? item.implicitWidth + 2 : -1
    Layout.maximumWidth: stretchy ? 420 : Number.POSITIVE_INFINITY
    sourceComponent: {
        switch (kind) {
        case "workspaces": return workspaces;
        case "window": return showsSong ? titleMedia : windowTitle;
        case "clock": return clock;
        case "media": return Settings.modules.media && !mediaTakesTitle ? media : null;
        case "tray": return tray;
        case "network": return network;
        case "bluetooth": return bluetooth;
        case "volume": return volume;
        case "battery": return battery;
        case "notifications": return Settings.modules.notifications ? notifications : null;
        case "power": return power;
        }
        return null;
    }
    Component { id: workspaces; Workspaces {} }
    Component { id: windowTitle; WindowTitle {} }
    Component { id: clock; Clock {} }
    Component { id: media; MediaWidget {} }
    Component { id: titleMedia; MediaWidget { textWidth: 340 } }
    Component { id: tray; Tray { win: root.win } }
    Component { id: network; Indicators { kind: "network" } }
    Component { id: bluetooth; Indicators { kind: "bluetooth" } }
    Component { id: volume; Indicators { kind: "volume" } }
    Component { id: battery; Indicators { kind: "battery" } }
    Component { id: notifications; Indicators { kind: "notifications" } }
    Component { id: power; Indicators { kind: "power" } }
}
