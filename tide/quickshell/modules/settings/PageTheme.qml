import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.components
import "../../config/palette.js" as Pal

ColumnLayout {
    id: page
    spacing: 14

    // ---- preset editor state ----
    property bool editing: false
    property string draftName: ""
    property var draft: ({})            // friendly keys: background, surface, text, accent, ...
    property string selKey: "accent"
    property string confirmDelete: ""
    readonly property var draftPalette: {
        const p = {};
        for (const k in draft) p[Pal.textKeys[k]] = draft[k];
        return Pal.complete(p);
    }
    function startEditing(name, palette) {
        draft = Pal.toEditor(palette);
        draftName = name;
        selKey = "accent";
        editing = true;
    }

    Label { text: "Theme"; font.pixelSize: Theme.fontSize + 8; font.bold: true }

    Section {
        title: "Colours come from"
        SettingRow {
            label: Settings.theme.mode === "preset" ? "Preset colors" : "The wallpaper"
            hint: Settings.theme.mode === "preset" ? "A palette you pick or make yourself" : "Built from the wallpaper's own colours"
            Segmented {
                options: [{ value: "preset", label: "Preset colors" }, { value: "wallpaper", label: "From wallpaper" }]
                current: Settings.theme.mode
                onPicked: v => Settings.theme.mode = v
            }
        }
        Label {
            visible: ThemeService.status !== ""
            Layout.fillWidth: true
            text: ThemeService.status
            color: Theme.urgent
            wrapMode: Text.Wrap
        }
    }

    // ================= preset colors =================
    Section {
        title: "Preset colors"
        visible: Settings.theme.mode === "preset" && !page.editing
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 10
            columnSpacing: 10
            Repeater {
                // built-in first, then your saved ones
                model: Theme.presetNames.map(n => ({ id: n, name: n, palette: Theme.presetPalette(n), file: "" }))
                    .concat(Theme.saved.map(s => ({ id: "file:" + s.file, name: s.name, palette: s.palette, file: s.file })))
                Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool sel: Settings.theme.preset === modelData.id
                    Layout.fillWidth: true
                    implicitHeight: 78
                    radius: 12
                    color: modelData.palette.bg
                    border.width: sel ? 2 : 1
                    border.color: sel ? Theme.accent : Theme.border
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.theme.preset = card.modelData.id }
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: card.modelData.name + (card.sel ? "  ✓" : "")
                                color: card.modelData.palette.text
                                font.family: Theme.font; font.pixelSize: Theme.fontSize; font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: card.modelData.file !== ""
                                text: "saved"
                                color: card.modelData.palette.textDim
                                font.family: Theme.font; font.pixelSize: Theme.fontSize - 3
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Swatches { pal: card.modelData.palette }
                            Item { Layout.fillWidth: true }
                            IconButton {
                                implicitWidth: 26; implicitHeight: 26; iconSize: 15
                                icon: "edit"
                                iconColor: card.modelData.palette.text
                                onClicked: page.startEditing(card.modelData.file ? card.modelData.name : card.modelData.name + " (mine)", card.modelData.palette)
                            }
                            IconButton {
                                visible: card.modelData.file !== ""
                                implicitWidth: 26; implicitHeight: 26; iconSize: 15
                                icon: page.confirmDelete === card.modelData.file ? "delete_forever" : "delete"
                                iconColor: page.confirmDelete === card.modelData.file ? card.modelData.palette.urgent : card.modelData.palette.text
                                onClicked: {
                                    if (page.confirmDelete === card.modelData.file) { ThemeService.deletePreset(card.modelData.file); page.confirmDelete = ""; }
                                    else page.confirmDelete = card.modelData.file;
                                }
                            }
                        }
                    }
                }
            }
            // "new" card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 78
                radius: 12
                color: newHover.containsMouse ? Theme.alpha(Theme.text, 0.06) : "transparent"
                border.width: 1
                border.color: Theme.border
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    Icon { icon: "add_circle"; color: Theme.accent }
                    Label { text: "Make your own" }
                }
                MouseArea { id: newHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.startEditing("My colors", Theme.p) }
            }
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.textDim
            font.pixelSize: Theme.fontSize - 2
            text: (page.confirmDelete ? "Click the bin again to delete " + page.confirmDelete + ".  " : "") +
                  "Your presets are plain .txt files in " + Paths.presets.replace(Paths.home, "~") + "; edit them by hand and the shell picks the change up."
        }
    }

    // ---- editor ----
    Section {
        title: "Make your own preset"
        visible: Settings.theme.mode === "preset" && page.editing

        SettingRow { label: "Name"
            TextField { value: page.draftName; onCommitted: t => page.draftName = t.trim() } }

        // the colours you can set; the rest is derived from them
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: Pal.editorKeys
                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool sel: page.selKey === modelData.key
                    implicitWidth: chipRow.implicitWidth + 20
                    implicitHeight: 34
                    radius: 17
                    color: sel ? Theme.accentSoft : Theme.overlay
                    border.width: sel ? 2 : 1
                    border.color: sel ? Theme.accent : Theme.border
                    RowLayout {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle { implicitWidth: 18; implicitHeight: 18; radius: 9; color: page.draft[chip.modelData.key] || "#000000"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2) }
                        Label { text: chip.modelData.label; color: chip.sel ? Theme.accentSoftText : Theme.text; font.pixelSize: Theme.fontSize - 1 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.selKey = chip.modelData.key }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            ColorPicker {
                Layout.preferredWidth: 300
                Layout.alignment: Qt.AlignTop
                color: page.draft[page.selKey] || "#888888"
                onPicked: hex => { const d = Object.assign({}, page.draft); d[page.selKey] = hex; page.draft = d; }
            }
            // live preview of the draft
            Rectangle {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                implicitHeight: 196
                radius: 12
                color: page.draftPalette.bg
                border.width: 1
                border.color: page.draftPalette.border
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    Rectangle {   // a little bar
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 14
                        color: page.draftPalette.surface
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 5
                            Rectangle { implicitWidth: 18; implicitHeight: 8; radius: 4; color: page.draftPalette.accent }
                            Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: page.draftPalette.textDim }
                            Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: page.draftPalette.muted }
                            Item { Layout.fillWidth: true }
                            Text { text: "18:30"; color: page.draftPalette.text; font.family: Theme.font; font.pixelSize: 11; font.bold: true }
                        }
                    }
                    Rectangle {   // a little panel
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: page.draftPalette.surfaceHi
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4
                            Text { text: "Preview"; color: page.draftPalette.text; font.family: Theme.font; font.pixelSize: 13; font.bold: true }
                            Text { text: "Secondary text looks like this"; color: page.draftPalette.textDim; font.family: Theme.font; font.pixelSize: 11 }
                            Item { Layout.fillHeight: true }
                            RowLayout {
                                spacing: 6
                                Rectangle {
                                    implicitWidth: 64; implicitHeight: 24; radius: 12; color: page.draftPalette.accent
                                    Text { anchors.centerIn: parent; text: "Button"; color: page.draftPalette.onAccent; font.family: Theme.font; font.pixelSize: 11 }
                                }
                                Rectangle { implicitWidth: 24; implicitHeight: 24; radius: 12; color: page.draftPalette.secondary }
                                Rectangle { implicitWidth: 24; implicitHeight: 24; radius: 12; color: page.draftPalette.tertiary }
                                Rectangle { implicitWidth: 24; implicitHeight: 24; radius: 12; color: page.draftPalette.urgent }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Label {
                Layout.fillWidth: true
                text: "Saves to savedpresetcolors/" + ThemeService.fileNameFor(page.draftName || "my colors")
                color: Theme.textDim
                font.pixelSize: Theme.fontSize - 2
                elide: Text.ElideMiddle
            }
            Rectangle {
                implicitWidth: cancelLbl.implicitWidth + 28; implicitHeight: 34; radius: 17
                color: cancelHover.containsMouse ? Theme.alpha(Theme.text, 0.08) : Theme.overlay
                Label { id: cancelLbl; anchors.centerIn: parent; text: "Cancel" }
                MouseArea { id: cancelHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.editing = false }
            }
            Rectangle {
                implicitWidth: saveLbl.implicitWidth + 28; implicitHeight: 34; radius: 17
                color: Theme.accent
                Label { id: saveLbl; anchors.centerIn: parent; text: "Save & apply"; color: Theme.accentText; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { ThemeService.savePreset(page.draftName || "My colors", page.draft); page.editing = false; }
                }
            }
        }
    }

    // ================= from wallpaper =================
    WallpaperColors {
        Layout.fillWidth: true
        visible: Settings.theme.mode === "wallpaper"
    }

    // ================= targets =================
    Section {
        title: "Apply colours to"
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; font.pixelSize: Theme.fontSize - 1
            text: "Each app gets a generated colour file; your own layouts are not touched. Kitty, btop, Discord, Hyprland borders and open Neovim windows update immediately, Starship on your next command; rofi, wlogout and fastfetch the next time they run." }
        Repeater {
            model: [
                { key: "applyKitty", label: "Kitty", file: "~/.config/kitty/qs-colors.conf" },
                { key: "applyHyprland", label: "Hyprland borders", file: "~/.config/hypr/tide-colors.lua" },
                { key: "applyRofi", label: "Rofi", file: "~/.config/rofi/colors.rasi" },
                { key: "applyWlogout", label: "wlogout", file: "~/.config/wlogout/colors.css" },
                { key: "applyNvim", label: "Neovim (Dusk Coast)", file: "~/.config/nvim/lua/tide_colors.lua" },
                { key: "applyBtop", label: "btop", file: "~/.config/btop/themes/tide.theme" },
                { key: "applyFastfetch", label: "fastfetch", file: "~/.config/fastfetch/config.jsonc, filled from your config.template.jsonc" },
                { key: "applyStarship", label: "Starship prompt", file: "~/.config/starship.toml: only the marked [palettes.tide] block at the end" },
                { key: "applyDiscord", label: "Discord (Vencord)", file: "~/.config/Vencord/themes/tide.theme.css. Enable it once in Discord: Settings → Vencord → Themes" }
            ]
            SettingRow {
                id: trow
                required property var modelData
                label: modelData.label
                hint: modelData.file
                Toggle { checked: Settings.theme[trow.modelData.key]; onToggled: v => Settings.theme[trow.modelData.key] = v }
            }
        }
        SettingRow {
            visible: Settings.theme.applyDiscord
            label: "Discord opacity"
            hint: "1 is solid, lower is more see-through. Needs Vencord's window transparency on (Settings → Vencord → Enable window transparency, then restart Discord)."
            Stepper { value: Settings.theme.discordOpacity; from: 0.2; to: 1; step: 0.05; decimals: 2; onChanged: v => Settings.theme.discordOpacity = v }
        }
    }
}
