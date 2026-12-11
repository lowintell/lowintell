pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which popout is open. Only one at a time.
// panel: "" | media | quicksettings | notifications | wallpaper
Singleton {
    id: root

    property string panel: ""
    property bool settingsOpen: false
    property string settingsPage: "general"
    property bool caffeine: false
    // screenshot mode: panels and menus stay open on click-off, notification pop-ups don't expire.
    // Not saved, so it's always off after a restart.
    property bool screenshotMode: false
    property string qsDetail: ""   // quick settings sub-view: "" | wifi | bluetooth
    property var barWindows: []   // bars register here so clicking them doesn't count as "outside"

    function toggle(name) {
        if (name === "wallpaper") { toggleSettings("wallpaper"); return; }   // the wallpaper grid lives in settings now
        panel = panel === name ? "" : name;
    }
    // open settings on a page; if it's already showing that page, close it
    function toggleSettings(page) {
        if (settingsOpen && settingsPage === pageId(page)) settingsOpen = false;
        else openSettings(page);
    }
    function open(name) { panel = name; }
    function close() { panel = ""; }
    function openQs(detail) { qsDetail = detail || ""; panel = "quicksettings"; }
    // settings pages; other names (e.g. "lockscreen") map to the closest one or fall back to General
    readonly property var settingsPages: ["general", "modules", "bar", "theme", "wallpaper", "notifications", "lock", "media", "dashboard", "about"]
    function pageId(page) {
        const p = String(page || "").toLowerCase();
        if (settingsPages.indexOf(p) >= 0) return p;
        if (p === "lockscreen" || p === "screenlock") return "lock";
        if (p === "colors" || p === "colours") return "theme";
        return "general";
    }
    function openSettings(page) {
        if (page) settingsPage = pageId(page);
        settingsOpen = true;
        panel = "";
    }

    // qs ipc call shell toggle wallpaper | media | quicksettings | notifications | settings
    IpcHandler {
        target: "shell"
        function toggle(name: string): void {
            if (name === "settings") root.settingsOpen = !root.settingsOpen;
            else root.toggle(name);
        }
        function close(): void { root.close(); }
        // qs ipc call shell screenshotMode   (toggle; prints the new state)
        function screenshotMode(): string { root.screenshotMode = !root.screenshotMode; return root.screenshotMode ? "on" : "off"; }
        // qs ipc call shell quick wifi | bluetooth | ""  (quick settings, optionally a sub-view)
        function quick(detail: string): void { root.openQs(detail); }
        // qs ipc call shell settings theme  (general | modules | bar | theme | wallpaper | notifications | lock | media)
        function settings(page: string): void { root.openSettings(page); }
        // SUPER+W: qs ipc call shell toggleSettings wallpaper
        function toggleSettings(page: string): void { root.toggleSettings(page); }
    }
}
