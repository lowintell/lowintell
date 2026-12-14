pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Every user setting lives in one file: <shell dir>/settings.json.
// Changing a property here (e.g. from the settings window) writes the file;
// editing the file by hand reloads it. Both apply live.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string file: Quickshell.shellDir + "/settings.json"
    property bool ready: false

    property alias general: adapter.general
    property alias modules: adapter.modules
    property alias dashboard: adapter.dashboard
    property alias launcher: adapter.launcher
    property alias bar: adapter.bar
    property alias theme: adapter.theme
    property alias wallpaper: adapter.wallpaper
    property alias notifications: adapter.notifications
    property alias lock: adapter.lock
    property alias media: adapter.media
    property alias power: adapter.power

    readonly property var defaultCards: [
        { id: "clock", on: true }, { id: "calendar", on: true }, { id: "weather", on: true },
        { id: "system", on: true }, { id: "media", on: true }, { id: "notifications", on: true },
        { id: "build", on: true }
    ]
    function setCard(id, on) { dashboard.cards = dashboard.cards.map(x => ({ id: x.id, on: x.id === id ? on : x.on })); }
    // drag and drop on the dashboard: put card `id` where card `targetId` is
    function moveCardTo(id, targetId) {
        if (id === targetId) return;
        const list = dashboard.cards.map(x => ({ id: x.id, on: x.on }));
        const from = list.findIndex(x => x.id === id);
        if (from < 0) return;
        const card = list.splice(from, 1)[0];
        let to = list.findIndex(x => x.id === targetId);
        if (to < 0) return;
        const origTo = dashboard.cards.findIndex(x => x.id === targetId);
        if (origTo > from) to++;          // moving down: land after the target
        list.splice(to, 0, card);
        dashboard.cards = list;
    }
    // original order, keeping which cards are switched off
    function resetCardOrder() {
        const on = {};
        dashboard.cards.forEach(x => on[x.id] = x.on);
        dashboard.cards = defaultCards.map(x => ({ id: x.id, on: on[x.id] !== undefined ? on[x.id] : x.on }));
    }
    function moveCard(id, delta) {
        const list = dashboard.cards.map(x => ({ id: x.id, on: x.on }));
        const i = list.findIndex(x => x.id === id), j = i + delta;
        if (i < 0 || j < 0 || j >= list.length) return;
        const t = list[i]; list[i] = list[j]; list[j] = t;
        dashboard.cards = list;
    }

    // All bar widgets, in display order. section: left | center | right | off
    readonly property var defaultWidgets: [
        { id: "workspaces", section: "left" },
        { id: "window", section: "left" },
        { id: "media", section: "center" },
        { id: "clock", section: "center" },
        { id: "tray", section: "right" },
        { id: "network", section: "right" },
        { id: "bluetooth", section: "right" },
        { id: "volume", section: "right" },
        { id: "battery", section: "right" },
        { id: "notifications", section: "right" },
        { id: "power", section: "right" }
    ]

    FileView {
        id: view
        path: root.file
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: root.ready = true
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) writeAdapter();
            else console.warn("settings.json could not be read:", FileViewError.toString(err));
            root.ready = true;
        }

        JsonAdapter {
            id: adapter

            property JsonObject general: JsonObject {
                property string font: "JetBrainsMono Nerd Font"
                property int fontSize: 13
                property int radius: 14
                property real opacity: 0.86
                property bool animations: true
                property bool use24h: true
            }

            property JsonObject modules: JsonObject {
                property bool bar: true
                property bool notifications: true
                property bool media: true
                property bool quickSettings: true
                property bool wallpaper: true
                property bool lockscreen: true
                property bool osd: true
                property bool dashboard: true
                property bool clipboard: true
                property bool launcher: true
            }

            // app launcher (SUPER+R). iconTheme: "" = system theme, or a theme folder name like "char-white"
            property JsonObject launcher: JsonObject {
                property string iconTheme: ""
            }

            // SUPER+D overlay. cards: which cards show, in order (on = shown)
            property JsonObject dashboard: JsonObject {
                property string edge: "left"           // left | right | top | bottom
                property int size: 440                 // width (left/right) or height (top/bottom)
                property var cards: root.defaultCards
                property string weatherCity: ""        // empty = weather card asks for a city
                property string weatherUnits: "c"      // c | f
                property bool buildNotify: true        // notification when an emerge finishes or fails
            }

            property JsonObject bar: JsonObject {
                property string position: "top"     // top | bottom
                property string style: "floating"   // floating | full
                property int height: 38
                property string background: "glass"   // glass (see-through + blur) | solid
                property real opacity: 0.55           // glass only
                property string songScroll: "hover"   // long song names: hover | always | off
                property int workspaces: 6
                property bool showEmptyWorkspaces: true
                property var widgets: root.defaultWidgets
            }

            property JsonObject theme: JsonObject {
                property string mode: "preset"          // preset | wallpaper
                property string preset: "Slate Tide"    // built-in name, or "file:<name>.txt" (savedpresetcolors/)
                property int sourceIndex: 0             // which of the wallpaper's main colours to build from
                property string scheme: "scheme-tonal-spot"
                property real contrast: 0
                property bool applyKitty: true
                property bool applyRofi: true
                property bool applyHyprland: true
                property bool applyWlogout: true
                property bool applyNvim: true
                property bool applyBtop: true
                property bool applyFastfetch: true
                property bool applyStarship: true       // [palettes.tide] block in ~/.config/starship.toml
                property bool applyDiscord: true        // ~/.config/Vencord/themes/tide.theme.css
                property real discordOpacity: 0.8       // how solid Discord's window is (1 = solid)
            }

            property JsonObject wallpaper: JsonObject {
                property string directory: root.home + "/Pictures/wallpapers"
                property string current: ""
                property string transition: "grow"   // awww --transition-type
                property real duration: 1.2
                property int fps: 60
                property bool followColors: true     // picking a wallpaper also switches colours to it
            }

            property JsonObject notifications: JsonObject {
                property bool dnd: false
                property string position: "top-right"  // top-right | top-left | bottom-right | bottom-left
                property int timeout: 6                // seconds a pop-up stays; 0 = until closed
                property bool appTimeouts: false       // true: apps that pick their own time get it
                property int maxPopups: 4
                property int historyLimit: 50
            }

            property JsonObject lock: JsonObject {
                property bool showMedia: true
                property bool blur: true
            }

            property JsonObject media: JsonObject {
                property string preferredPlayer: "firefox"
                property bool visualizer: true      // cava ring around the album art
                property int visualizerBars: 64
                property int visualizerFps: 30
                property string visualizerSource: "firefox"   // firefox (only Firefox's audio) | all (everything you hear)
                property bool eqEnabled: false      // equalizer for Firefox's audio only (EqService)
                property var eqGains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]   // dB at 31 63 125 250 500 1k 2k 4k 8k 16k
                property string eqPreset: "flat"
                property bool rotateArt: true       // spin the circular art while playing
            }

            // tuned profile used by each power button in quick settings
            property JsonObject power: JsonObject {
                property string saver: "powersave"
                property string balanced: "balanced"
                property string performance: "throughput-performance"
            }
        }
    }

    // Helpers for the widget list (it must be reassigned, not mutated, to be saved).
    function widgetSection(id) {
        const w = bar.widgets.find(x => x.id === id);
        return w ? w.section : "off";
    }
    function setWidgetSection(id, section) {
        const list = bar.widgets.map(x => ({ id: x.id, section: x.section }));
        const w = list.find(x => x.id === id);
        if (w) w.section = section; else list.push({ id: id, section: section });
        bar.widgets = list;
    }
    function moveWidget(id, delta) {
        const list = bar.widgets.map(x => ({ id: x.id, section: x.section }));
        const i = list.findIndex(x => x.id === id);
        const j = i + delta;
        if (i < 0 || j < 0 || j >= list.length) return;
        const t = list[i]; list[i] = list[j]; list[j] = t;
        bar.widgets = list;
    }
    // Widgets added in a later version show up even with an older settings file.
    onReadyChanged: if (ready) {
        const have = bar.widgets.map(x => x.id);
        const missing = defaultWidgets.filter(x => have.indexOf(x.id) < 0);
        if (missing.length) bar.widgets = bar.widgets.concat(missing.map(x => ({ id: x.id, section: "off" })));
        // same for dashboard cards
        const haveCards = dashboard.cards.map(x => x.id);
        const newCards = defaultCards.filter(x => haveCards.indexOf(x.id) < 0);
        if (newCards.length) dashboard.cards = dashboard.cards.concat(newCards.map(x => ({ id: x.id, on: x.on })));
    }
}
