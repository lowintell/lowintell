import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Wallpapers: pick one from the grid (set through awww). Opened with SUPER+W.
// Colours are on the Theme tab.
ColumnLayout {
    id: page
    spacing: 14

    Component.onCompleted: WallpaperService.refresh()

    RowLayout {
        Layout.fillWidth: true
        Label { text: "Wallpaper"; font.pixelSize: Theme.fontSize + 8; font.bold: true; Layout.fillWidth: true }
        IconButton { icon: "shuffle"; onClicked: WallpaperService.random() }
        Label { text: "Random"; color: Theme.textDim }
    }

    // ---- the grid ----
    Section {
        title: WallpaperService.loading ? "Wallpapers (making thumbnails…)" : "Wallpapers (" + WallpaperService.items.length + ")"
        Label {
            visible: WallpaperService.error !== ""
            Layout.fillWidth: true
            text: WallpaperService.error
            color: Theme.urgent
            wrapMode: Text.Wrap
        }
        Grid {
            id: grid
            columns: 3
            spacing: 8
            // Section has 14px padding each side; derive from the page width, which never
            // depends on the grid (sizing from the grid's own width caused a layout loop)
            readonly property real cellW: Math.floor((page.width - 28 - spacing * (columns - 1)) / columns)
            Repeater {
                model: WallpaperService.items
                Rectangle {
                    id: cell
                    required property var modelData
                    readonly property bool isCurrent: modelData.path === WallpaperService.current
                    readonly property bool hovered: hover.containsMouse
                    width: grid.cellW
                    height: width * 0.5625
                    radius: 10
                    color: Theme.overlay
                    // the picture never changes size; hover/selection are drawn on top of it
                    Art {
                        anchors.fill: parent
                        radius: cell.radius
                        source: "file://" + cell.modelData.thumb
                    }
                    // dims slightly on hover
                    Rectangle {
                        anchors.fill: parent
                        radius: cell.radius
                        color: Theme.bgDeep
                        opacity: cell.hovered && !cell.isCurrent ? 0.18 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                    }
                    // outline: accent when selected, soft when hovered
                    Rectangle {
                        anchors.fill: parent
                        radius: cell.radius
                        color: "transparent"
                        border.width: cell.isCurrent ? 3 : 2
                        border.color: cell.isCurrent ? Theme.accent : Theme.alpha(Theme.text, 0.6)
                        opacity: cell.isCurrent || cell.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                    }
                    Rectangle {
                        visible: cell.isCurrent
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        width: 24; height: 24; radius: 12
                        color: Theme.accent
                        Icon { anchors.centerIn: parent; icon: "check"; size: 16; color: Theme.accentText }
                    }
                    // file name, fades in on hover
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 6
                        height: 22
                        radius: 6
                        color: Theme.alpha(Theme.bgDeep, 0.75)
                        opacity: cell.hovered ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                        Label {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            text: cell.modelData.name
                            font.pixelSize: Theme.fontSize - 3
                        }
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WallpaperService.set(cell.modelData.path)
                    }
                }
            }
        }
    }

    Section {
        title: "Colours"
        SettingRow {
            label: "Match colours to the wallpaper I pick"
            hint: "Picking a wallpaper switches the whole system to its colours, even if a preset was on. Style and colour choice are on the Theme tab."
            Toggle { checked: Settings.wallpaper.followColors; onToggled: v => Settings.wallpaper.followColors = v }
        }
    }

    // ---- awww ----
    Section {
        title: "Transition (awww)"
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: WallpaperService.transitions
                Segmented {
                    required property string modelData
                    options: [modelData]
                    current: Settings.wallpaper.transition
                    onPicked: v => Settings.wallpaper.transition = v
                }
            }
        }
        SettingRow { label: "Duration"
            Stepper { value: Settings.wallpaper.duration; from: 0.2; to: 5; step: 0.2; decimals: 1; suffix: " s"; onChanged: v => Settings.wallpaper.duration = v } }
        SettingRow { label: "Frame rate"; hint: "Lower uses less CPU during the transition"
            Segmented { options: [30, 60]; current: Settings.wallpaper.fps; onPicked: v => Settings.wallpaper.fps = v } }
        SettingRow { label: "Folder"; hint: "Images in this folder appear in the grid"
            TextField { value: Settings.wallpaper.directory; onCommitted: t => { Settings.wallpaper.directory = t.replace(/^~/, Paths.home); WallpaperService.refresh(); } } }
    }
}
