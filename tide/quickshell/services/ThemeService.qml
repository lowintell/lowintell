pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../config/palette.js" as Pal
import "templates.js" as T

// 1. Wallpaper colours: ffmpeg shrinks the wallpaper to 48x27 px, we find its main
//    colours ourselves (works for dark/muted images where matugen's own picker gives
//    up and falls back to Google blue), then matugen builds every scheme style from
//    the colour you chose, so the settings can show a preview of each.
// 2. Whenever the active palette changes, writes the colour files for kitty / rofi /
//    Hyprland / wlogout / Neovim / btop / fastfetch and tells running apps to reload.
// 3. Saves and deletes your own presets (txt files in savedpresetcolors/).
Singleton {
    id: root

    property string status: ""
    readonly property bool wallpaperMode: Settings.theme.mode === "wallpaper"
    readonly property var schemes: [
        { id: "scheme-tonal-spot", label: "Tonal" },
        { id: "scheme-content", label: "Faithful" },
        { id: "scheme-fidelity", label: "Fidelity" },
        { id: "scheme-vibrant", label: "Vibrant" },
        { id: "scheme-expressive", label: "Expressive" },
        { id: "scheme-fruit-salad", label: "Fruit salad" },
        { id: "scheme-rainbow", label: "Rainbow" },
        { id: "scheme-neutral", label: "Neutral" },
        { id: "scheme-monochrome", label: "Monochrome (greys)" }
    ]

    // styles that should match how colourful the wallpaper really is (the others are deliberately bold)
    readonly property var faithful: ["scheme-tonal-spot", "scheme-content", "scheme-fidelity", "scheme-neutral"]

    property var sourceColors: []       // main colours of the current wallpaper
    property string extractedFor: ""
    property var previews: ({})         // scheme id -> palette, for the current source colour
    readonly property string sourceColor: sourceColors.length
        ? sourceColors[Math.min(Settings.theme.sourceIndex, sourceColors.length - 1)] : ""

    // ---------- generate from wallpaper ----------
    // also runs while the Theme settings page is open, so its previews are live
    readonly property bool needed: wallpaperMode || (UiState.settingsOpen && UiState.settingsPage === "theme")
    readonly property string genKey: needed
        ? [Settings.wallpaper.current, Settings.theme.scheme, Settings.theme.contrast, Settings.theme.sourceIndex].join("|") : ""
    onGenKeyChanged: if (Settings.ready && genKey !== "") genTimer.restart()
    Connections {
        target: Settings
        function onReadyChanged() {
            if (!Settings.ready) return;
            if (root.genKey !== "") genTimer.restart();
            exportTimer.restart();   // unchanged files are skipped, so this is cheap
        }
    }
    Timer { id: genTimer; interval: 150; onTriggered: root.generate() }
    // if settings were already loaded before this service existed (e.g. after a reload),
    // onReadyChanged never fires: check the generated files once at start anyway
    Component.onCompleted: if (Settings.ready) { if (genKey !== "") genTimer.restart(); exportTimer.restart(); }

    function generate() {
        const img = Settings.wallpaper.current;
        if (!img) { status = "No wallpaper set yet: pick one first."; return; }
        if (extractedFor !== img) {
            extract.command = ["sh", "-c", 'ffmpeg -loglevel error -i "$1" -frames:v 1 -vf scale=48:27 -f rawvideo -pix_fmt rgb24 - | od -An -tx1 -v', "sh", img];
            extract.target = img;
            extract.running = true;
        } else {
            runMatugen();
        }
    }

    Process {
        id: extract
        property string target
        stdout: StdioCollector {
            onStreamFinished: {
                const bytes = text.trim().split(/\s+/).map(h => parseInt(h, 16));
                const px = [];
                for (let i = 0; i + 2 < bytes.length; i += 3) px.push([bytes[i], bytes[i + 1], bytes[i + 2]]);
                root.sourceColors = Pal.dominant(px, 6);
                root.extractedFor = extract.target;
                if (!root.sourceColors.length) root.status = "Couldn't read colours from the wallpaper.";
                else root.runMatugen();
            }
        }
    }

    function runMatugen() {
        if (!sourceColor) return;
        matugen.command = ["sh", "-c",
            'src=$1 contrast=$2; shift 2; for t in "$@"; do printf "\\n@@SCHEME %s\\n" "$t"; matugen color hex "$src" --dry-run -q -j hex --mode dark --contrast "$contrast" -t "$t"; done',
            "sh", sourceColor, String(Settings.theme.contrast)].concat(schemes.map(s => s.id));
        matugen.running = true;
    }

    Process {
        id: matugen
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                text.split("\n@@SCHEME ").slice(1).forEach(chunk => {
                    const nl = chunk.indexOf("\n");
                    const id = chunk.slice(0, nl).trim();
                    try {
                        let pal = Pal.fromMatugen(JSON.parse(chunk.slice(nl + 1)));
                        // the faithful styles stay as grey/colourful as the picked colour
                        if (root.faithful.indexOf(id) >= 0) pal = Pal.tameToSource(pal, root.sourceColor);
                        out[id] = pal;
                    } catch (e) {}
                });
                root.previews = out;
                const pal = out[Settings.theme.scheme] || out["scheme-tonal-spot"];
                if (!pal) { root.status = "matugen gave no output."; return; }
                root.status = "";
                Theme.generated = pal;
                saveGenerated.command = ["sh", "-c", 'printf "%s" "$1" > "$2"', "sh", JSON.stringify(pal),
                                         Paths.cache + "/wallpaper-palette.json"];
                saveGenerated.running = true;
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) root.status = "matugen: " + text.trim().split("\n").pop()
        }
        onExited: code => {
            if (code === 127) root.status = "matugen is not installed (x11-misc/matugen from GURU).";
        }
    }
    Process { id: saveGenerated }

    // ---------- your own presets ----------
    function fileNameFor(name) {
        const base = String(name).replace(/[^A-Za-z0-9 _-]/g, "").trim().replace(/\s+/g, "-");
        return (base || "my-colors") + ".txt";
    }
    // colors: { background, surface, text, accent, secondary, tertiary, urgent }
    function savePreset(name, colors) {
        const file = fileNameFor(name);
        presetWriter.file = file;
        presetWriter.command = ["sh", Paths.scripts + "/write-if-changed.sh", Paths.presets + "/" + file, Pal.toText(name, colors)];
        presetWriter.running = true;
        return file;
    }
    function deletePreset(file) {
        if (!file || file.indexOf("/") >= 0) return;
        if (Settings.theme.preset === "file:" + file) Settings.theme.preset = "Slate Tide";
        presetRemover.command = ["rm", "-f", "--", Paths.presets + "/" + file];
        presetRemover.running = true;
    }
    Process {
        id: presetWriter
        property string file
        onExited: {
            Theme.reloadSaved();
            Settings.theme.mode = "preset";
            Settings.theme.preset = "file:" + file;
        }
    }
    Process { id: presetRemover; onExited: Theme.reloadSaved() }

    // ---------- export to other apps ----------
    property string fastfetchTemplate: ""
    FileView {
        path: Paths.config + "/fastfetch/config.template.jsonc"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { root.fastfetchTemplate = text(); exportTimer.restart(); }
    }

    // starship.toml is yours; only its marked colour block is rewritten (see templates.js)
    property string starshipText: ""
    FileView {
        path: Paths.config + "/starship.toml"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { root.starshipText = text(); exportTimer.restart(); }
    }

    readonly property string exportKey: JSON.stringify(Theme.p) + [
        Settings.theme.applyKitty, Settings.theme.applyRofi, Settings.theme.applyHyprland,
        Settings.theme.applyWlogout, Settings.theme.applyNvim, Settings.theme.applyBtop,
        Settings.theme.applyFastfetch, Settings.theme.applyDiscord, Settings.theme.discordOpacity, Settings.theme.applyStarship].join()
    onExportKeyChanged: if (Settings.ready) exportTimer.restart()
    Timer { id: exportTimer; interval: 400; onTriggered: root.exportAll() }

    function exportAll() {
        if (writer.running) { exportTimer.restart(); return; }
        const p = Theme.p, c = Paths.config, s = Settings.theme;
        const args = [Paths.scripts + "/write-if-changed.sh"];
        if (s.applyKitty) args.push(c + "/kitty/qs-colors.conf", T.kitty(p));
        if (s.applyRofi) args.push(c + "/rofi/colors.rasi", T.rofi(p));
        if (s.applyHyprland) args.push(c + "/hypr/tide-colors.lua", T.hyprland(p));
        if (s.applyWlogout) args.push(c + "/wlogout/colors.css", T.wlogout(p));
        if (s.applyNvim) args.push(c + "/nvim/lua/tide_colors.lua", T.nvim(p));
        if (s.applyBtop) args.push(c + "/btop/themes/tide.theme", T.btop(p));
        if (s.applyStarship && starshipText.indexOf('palette = "tide"') >= 0)
            args.push(c + "/starship.toml", T.starship(starshipText, p));
        if (s.applyDiscord) args.push(c + "/Vencord/themes/tide.theme.css", T.discord(p, s.discordOpacity));
        if (s.applyFastfetch && fastfetchTemplate) args.push(c + "/fastfetch/config.jsonc", T.fastfetch(fastfetchTemplate, p));
        if (args.length === 1) return;
        writer.command = ["sh"].concat(args);
        writer.running = true;
    }

    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: {
                const changed = text.split("\n").filter(x => x);
                if (!changed.length) return;
                const hooks = [Paths.scripts + "/reload-apps.sh"];
                const has = name => changed.some(x => x.indexOf(name) >= 0);
                if (has("/kitty/")) hooks.push("kitty");
                if (has("/nvim/")) hooks.push("nvim");
                if (has("/btop/")) hooks.push("btop");
                if (has("/hypr/")) hooks.push("hypr", T.hyprEval(Theme.p));
                if (hooks.length > 1) { reloader.command = ["sh"].concat(hooks); reloader.running = true; }
            }
        }
    }
    Process { id: reloader }

    // qs ipc call theme preset "Slate Tide" | wallpaper | regenerate
    IpcHandler {
        target: "theme"
        function preset(name: string): void { Settings.theme.preset = name; Settings.theme.mode = "preset"; }
        function wallpaper(): void { Settings.theme.mode = "wallpaper"; }
        function regenerate(): void { root.extractedFor = ""; root.generate(); }
        function sources(): string { return root.sourceColors.join(" "); }
        // qs ipc call theme color accentSoft  (prints a colour of the active palette)
        function color(key: string): string { return String(Theme.p[key]); }
    }
}
