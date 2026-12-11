pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "palette.js" as Pal

// The active palette, from one of:
//   - a built-in preset ("Slate Tide", ...)
//   - a saved preset file: Settings.theme.preset = "file:<name>.txt" in Paths.presets
//   - the wallpaper (ThemeService runs matugen; result cached so restarts are instant)
Singleton {
    id: root

    property var generated: null
    readonly property bool fromWallpaper: Settings.theme.mode === "wallpaper" && generated !== null
    readonly property var p: fromWallpaper ? Pal.complete(generated) : presetPalette(Settings.theme.preset)
    readonly property var presetNames: Pal.presetNames

    // saved presets: [{ file, name, palette }]
    property var saved: []
    function presetPalette(name) {
        if (String(name).startsWith("file:")) {
            const s = saved.find(x => x.file === name.slice(5));
            return s ? s.palette : Pal.preset("Slate Tide");
        }
        return Pal.preset(name);
    }
    function reloadSaved() { if (!lister.running) lister.running = true; }

    Process {
        id: lister
        running: true
        command: ["sh", "-c", 'mkdir -p "$1"; for f in "$1"/*.txt; do [ -f "$f" ] || continue; printf "\n@@FILE %s\n" "${f##*/}"; cat "$f"; done', "sh", Paths.presets]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = [];
                text.split("\n@@FILE ").slice(1).forEach(chunk => {
                    const nl = chunk.indexOf("\n");
                    const file = chunk.slice(0, nl).trim();
                    const parsed = Pal.fromText(chunk.slice(nl + 1));
                    if (parsed) list.push({ file: file, name: parsed.name || file.replace(/\.txt$/, ""), palette: parsed.palette });
                    else console.warn("Preset " + file + " skipped: it needs at least background, text and accent.");
                });
                list.sort((a, b) => a.name.localeCompare(b.name));
                root.saved = list;
            }
        }
    }

    // live-reload the preset file in use when it's edited by hand
    FileView {
        path: String(Settings.theme.preset).startsWith("file:") ? Paths.presets + "/" + Settings.theme.preset.slice(5) : ""
        printErrors: false
        watchChanges: true
        onFileChanged: root.reloadSaved()
    }

    readonly property color bg: p.bg
    readonly property color bgDeep: p.bgDeep
    readonly property color surface: p.surface
    readonly property color surfaceHi: p.surfaceHi
    readonly property color overlay: p.overlay
    readonly property color border: p.border
    readonly property color text: p.text
    readonly property color textDim: p.textDim
    readonly property color muted: p.muted
    readonly property color accent: p.accent
    readonly property color accentText: p.onAccent        // "onX" names are reserved for QML signal handlers
    readonly property color accentSoft: p.accentSoft
    readonly property color accentSoftText: p.onAccentSoft
    readonly property color secondary: p.secondary
    readonly property color tertiary: p.tertiary
    readonly property color urgent: p.urgent
    readonly property color warn: p.warn
    readonly property color ok: p.ok

    // translucent panel body
    // shared by the bar, panels (media, quick settings, notifications), pop-ups and the OSD,
    // so they all match: glass = see-through + blurred by Hyprland, solid = opaque
    readonly property bool glass: Settings.bar.background !== "solid"
    readonly property color panel: glass ? alpha(bg, Settings.bar.opacity) : bg
    readonly property color card: alpha(surfaceHi, 0.55)

    readonly property string font: Settings.general.font
    readonly property int fontSize: Settings.general.fontSize
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property int radius: Settings.general.radius
    readonly property int anim: Settings.general.animations ? 220 : 0

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    FileView {
        path: Paths.cache + "/wallpaper-palette.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.generated = JSON.parse(text()); } catch (e) { root.generated = null; }
        }
    }
}
