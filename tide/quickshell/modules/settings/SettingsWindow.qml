import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.components

// The settings GUI. Every control writes straight into Settings (settings.json),
// and everything applies live.
FloatingWindow {
    id: win
    title: "Tide Settings"
    visible: UiState.settingsOpen
    color: Theme.bg
    implicitWidth: 940
    implicitHeight: 660
    onVisibleChanged: if (!visible) UiState.settingsOpen = false

    readonly property var pages: [
        { id: "general", label: "General", icon: "tune" },
        { id: "modules", label: "Modules", icon: "widgets" },
        { id: "bar", label: "Bar", icon: "toolbar" },
        { id: "theme", label: "Theme", icon: "palette" },
        { id: "wallpaper", label: "Wallpaper", icon: "wallpaper" },
        { id: "notifications", label: "Notifications", icon: "notifications" },
        { id: "lock", label: "Lockscreen", icon: "lock" },
        { id: "media", label: "Media", icon: "music_note" },
        { id: "dashboard", label: "Dashboard", icon: "dashboard" },
        { id: "about", label: "About", icon: "info" }
    ]

    Shortcut { sequence: "Escape"; onActivated: UiState.settingsOpen = false }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // sidebar
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 210
            color: Theme.bgDeep
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4
                RowLayout {
                    Layout.bottomMargin: 12
                    Layout.leftMargin: 6
                    spacing: 8
                    Icon { icon: "waves"; size: 24; color: Theme.accent }
                    Label { text: "Tide"; font.pixelSize: Theme.fontSize + 6; font.bold: true }
                }
                Repeater {
                    model: win.pages
                    Rectangle {
                        id: nav
                        required property var modelData
                        readonly property bool sel: UiState.settingsPage === modelData.id
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 10
                        color: sel ? Theme.accentSoft : navHover.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            spacing: 10
                            Icon { icon: nav.modelData.icon; filled: nav.sel; color: nav.sel ? Theme.accentSoftText : Theme.textDim }
                            Label { text: nav.modelData.label; color: nav.sel ? Theme.accentSoftText : Theme.text; Layout.fillWidth: true }
                        }
                        MouseArea { id: navHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: UiState.settingsPage = nav.modelData.id }
                    }
                }
                Item { Layout.fillHeight: true }
                Label {
                    Layout.fillWidth: true
                    text: "Saved to " + Settings.file.replace(Paths.home, "~")
                    color: Theme.muted
                    font.pixelSize: Theme.fontSize - 3
                    wrapMode: Text.WrapAnywhere
                }
            }
        }

        // page
        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: page.implicitHeight + 48
            boundsBehavior: Flickable.StopAtBounds
            Loader {
                id: page
                x: 24
                y: 24
                width: flick.width - 48
                source: "Page" + UiState.settingsPage.charAt(0).toUpperCase() + UiState.settingsPage.slice(1) + ".qml"
                onLoaded: flick.contentY = 0
            }
        }
    }
}
