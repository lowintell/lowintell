import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components

// Equalizer for Firefox's audio (see EqService). Opens from the media panel, or
// `qs ipc call shell toggle equalizer`.
Popout {
    id: eq
    name: "equalizer"
    align: { const s = Settings.widgetSection("media"); return s === "left" ? "left" : s === "right" ? "right" : "center"; }
    contentWidth: 470
    contentHeight: col.implicitHeight + 32

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            IconButton { icon: "arrow_back"; implicitWidth: 30; implicitHeight: 30; onClicked: UiState.open("media") }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Label { text: "Equalizer"; font.bold: true; font.pixelSize: Theme.fontSize + 2 }
                Label {
                    font.pixelSize: Theme.fontSize - 2
                    color: EqService.active ? Theme.accent : Theme.textDim
                    text: !Settings.media.eqEnabled ? "Off · only Firefox would be affected"
                        : !EqService.active ? "Starting…"
                        : EqService.routedCount > 0 ? "On · Firefox is going through it"
                        : "On · waiting for Firefox to play something"
                }
            }
            Toggle { checked: Settings.media.eqEnabled; onToggled: v => Settings.media.eqEnabled = v }
        }

        // presets
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: EqService.presetNames
                Rectangle {
                    required property var modelData
                    readonly property bool current: EqService.preset === modelData[0]
                    height: 28
                    width: chipText.implicitWidth + 22
                    radius: 14
                    color: current ? Theme.accent : chipHover.hovered ? Theme.alpha(Theme.text, 0.08) : Theme.card
                    border.width: 1
                    border.color: current ? Theme.accent : Theme.alpha(Theme.border, 0.6)
                    Label { id: chipText; anchors.centerIn: parent; text: parent.modelData[1]; color: parent.current ? Theme.accentText : Theme.text; font.pixelSize: Theme.fontSize - 1 }
                    HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: EqService.usePreset(parent.modelData[0]) }
                }
            }
            Label {
                visible: EqService.preset === "custom"
                height: 28; verticalAlignment: Text.AlignVCenter; leftPadding: 4
                text: "Custom"; color: Theme.accent; font.pixelSize: Theme.fontSize - 1
            }
        }

        // the bands
        Item {
            Layout.fillWidth: true
            implicitHeight: 210
            opacity: Settings.media.eqEnabled ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }

            // 0 dB line across all sliders
            Rectangle {
                x: 0; width: parent.width; height: 1
                y: 20 + (bands.sliderH / 2)
                color: Theme.alpha(Theme.border, 0.7)
            }
            Row {
                id: bands
                readonly property real sliderH: 160
                anchors.fill: parent
                Repeater {
                    model: EqService.freqs.length
                    Item {
                        id: band
                        required property int index
                        readonly property real db: EqService.gains[index] || 0
                        width: bands.width / EqService.freqs.length
                        height: bands.height

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            text: (band.db > 0 ? "+" : "") + band.db.toFixed(band.db % 1 ? 1 : 0)
                            color: band.db === 0 ? Theme.muted : Theme.text
                            font.pixelSize: Theme.fontSize - 3
                        }
                        // slider: -12 dB at the bottom, +12 dB at the top
                        Item {
                            id: track
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 20
                            width: 28
                            height: bands.sliderH
                            readonly property real zeroY: height / 2
                            readonly property real valueY: height / 2 - (band.db / 12) * (height / 2)
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4; height: parent.height; radius: 2
                                color: Theme.overlay
                            }
                            // filled part from 0 dB to the value
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4; radius: 2
                                y: Math.min(track.zeroY, track.valueY)
                                height: Math.abs(track.valueY - track.zeroY)
                                color: band.db >= 0 ? Theme.accent : Theme.secondary
                            }
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: track.valueY - 8
                                color: drag.pressed || drag.containsMouse ? Theme.accent : Theme.text
                                border.width: 2
                                border.color: Theme.panel
                            }
                            MouseArea {
                                id: drag
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                function set(y) { EqService.setGain(band.index, ((track.height / 2) - (y - 6)) / (track.height / 2) * 12); }
                                onPressed: m => set(m.y)
                                onPositionChanged: m => { if (pressed) set(m.y); }
                                onDoubleClicked: EqService.setGain(band.index, 0)
                                onWheel: w => EqService.setGain(band.index, band.db + (w.angleDelta.y > 0 ? 0.5 : -0.5))
                            }
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            readonly property int f: EqService.freqs[band.index]
                            text: f >= 1000 ? (f / 1000) + "k" : f
                            color: Theme.textDim
                            font.pixelSize: Theme.fontSize - 2
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                // boosts next to each other add up, and the whole song is turned down to make room
                readonly property bool bigDrop: EqService.preamp <= -10
                color: bigDrop ? Theme.warn : Theme.textDim
                font.pixelSize: Theme.fontSize - 2
                text: bigDrop
                    ? "Everything is turned down " + (-EqService.preamp).toFixed(1) + " dB to make room for the boosts, because sliders next to each other add up. For more bass without losing volume, lower the other bands instead of raising neighbouring ones."
                    : EqService.preamp < 0
                    ? "Volume lowered " + (-EqService.preamp).toFixed(1) + " dB so boosts don't distort. Double-click a slider to reset it."
                    : "Drag or scroll a slider. Double-click to reset it."
            }
            IconButton { icon: "restart_alt"; implicitWidth: 30; implicitHeight: 30; onClicked: EqService.usePreset("flat") }
        }
    }
}
