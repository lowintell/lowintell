import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// The wallpaper's own colours + scheme styles with previews.
// Shown on both the Theme and the Wallpaper settings pages.
ColumnLayout {
    spacing: 14
        Section {
            title: "Colours in this wallpaper"
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Art {
                    Layout.preferredWidth: 160
                    Layout.preferredHeight: 90
                    source: Settings.wallpaper.current ? "file://" + Settings.wallpaper.current : ""
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Theme.textDim
                        font.pixelSize: Theme.fontSize - 1
                        text: "Pick the colour the theme is built from. The first is the most prominent one."
                    }
                    Row {
                        spacing: 8
                        Repeater {
                            model: ThemeService.sourceColors
                            Rectangle {
                                id: src
                                required property string modelData
                                required property int index
                                readonly property bool sel: Math.min(Settings.theme.sourceIndex, ThemeService.sourceColors.length - 1) === index
                                width: 34; height: 34; radius: 17
                                color: modelData
                                border.width: sel ? 3 : 1
                                border.color: sel ? Theme.text : Qt.rgba(1, 1, 1, 0.15)
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.theme.sourceIndex = src.index }
                            }
                        }
                    }
                }
            }
        }

        Section {
            title: "Style"
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                rowSpacing: 8
                columnSpacing: 8
                Repeater {
                    model: ThemeService.schemes
                    Rectangle {
                        id: sc
                        required property var modelData
                        readonly property var pal: ThemeService.previews[modelData.id]
                        readonly property bool sel: Settings.theme.scheme === modelData.id
                        Layout.fillWidth: true
                        implicitHeight: 64
                        radius: 10
                        color: pal ? pal.bg : Theme.overlay
                        border.width: sel ? 2 : 1
                        border.color: sel ? (pal ? pal.accent : Theme.accent) : Theme.border
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6
                            Text {
                                text: sc.modelData.label + (sc.sel ? "  ✓" : "")
                                color: sc.pal ? sc.pal.text : Theme.text
                                font.family: Theme.font; font.pixelSize: Theme.fontSize - 1; font.bold: true
                            }
                            Swatches { pal: sc.pal; size: 14 }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.theme.scheme = sc.modelData.id }
                    }
                }
            }
            SettingRow { label: "Contrast"; hint: "-1 (soft) to 1 (strong)"
                Stepper { value: Settings.theme.contrast; from: -1; to: 1; step: 0.1; decimals: 1; onChanged: v => Settings.theme.contrast = v } }
        }
}
