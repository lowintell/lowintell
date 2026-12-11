pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Lists ~/Pictures/wallpapers (with cached thumbnails) and sets wallpapers through awww.
// awww-daemon itself remembers the last image and restores it on login.
Singleton {
    id: root

    property var items: []        // [{ path, thumb, name }]
    property bool loading: false
    property string error: ""
    readonly property string current: Settings.wallpaper.current
    readonly property var transitions: ["simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "any", "outer", "random", "none"]

    function refresh() {
        if (scan.running) return;
        pending = [];
        loading = true;
        scan.command = ["sh", Paths.scripts + "/thumbs.sh", Settings.wallpaper.directory, Paths.cache + "/thumbs"];
        scan.running = true;
    }

    property var pending: []
    Process {
        id: scan
        // lines stream in while thumbnails are made, so the grid fills progressively
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split("\t");
                if (parts.length < 2) return;
                const p = parts[0];
                root.pending.push({ path: p, thumb: parts[1], name: p.slice(p.lastIndexOf("/") + 1) });
            }
        }
        onExited: code => {
            root.items = root.pending.slice();
            root.loading = false;
            root.error = root.items.length ? "" : "No images found in " + Settings.wallpaper.directory;
        }
    }

    function set(path) {
        if (!path) return;
        const w = Settings.wallpaper;
        awww.command = ["awww", "img", path,
                        "--transition-type", w.transition,
                        "--transition-duration", String(w.duration),
                        "--transition-fps", String(w.fps)];
        awww.running = true;
        if (path !== w.current) {
            // a new wallpaper starts from neutral: contrast 0 and its most prominent colour,
            // instead of carrying over tweaks made for the previous one
            Settings.theme.contrast = 0;
            Settings.theme.sourceIndex = 0;
        }
        w.current = path;
        // colours follow the wallpaper you pick, even if a preset was active
        if (w.followColors) Settings.theme.mode = "wallpaper";
    }
    function random() {
        if (!items.length) return;
        let pick = items[Math.floor(Math.random() * items.length)].path;
        if (pick === current && items.length > 1) pick = items[(items.findIndex(i => i.path === pick) + 1) % items.length].path;
        set(pick);
    }

    Process {
        id: awww
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) {
                root.error = "awww: " + text.trim();
                console.warn(root.error);
            }
        }
    }

    // If the settings file has no wallpaper yet, adopt whatever awww is showing.
    Process {
        id: query
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/image: (.+)$/m);
                if (m && !Settings.wallpaper.current) Settings.wallpaper.current = m[1].trim();
            }
        }
    }
    Connections {
        target: Settings
        function onReadyChanged() { if (Settings.ready) query.running = true; }
    }
    Component.onCompleted: if (Settings.ready) query.running = true

    // qs ipc call wallpaper set /path/to/img | random | picker
    IpcHandler {
        target: "wallpaper"
        function set(path: string): void { root.set(path); }
        function random(): void {
            if (!root.items.length) { root.refresh(); randomAfterScan.start(); } else root.random();
        }
        function current(): string { return root.current; }
    }
    Timer { id: randomAfterScan; interval: 300; repeat: true; onTriggered: if (!scan.running) { stop(); root.random(); } }
}
