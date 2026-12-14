pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Clipboard history (cliphist) for the clipboard panel. Nothing runs while the panel is closed:
// the list is read when it opens, and image thumbnails are made only for rows that are shown,
// in the background, into the same cache the old rofi script used (~/.cache/cliphist-thumbs).
// Pins are separate copies in ~/.local/share/tide-shell/clip-pins, so neither "Clear all" nor
// cliphist dropping old entries (it keeps 750) can touch them.
Singleton {
    id: root

    readonly property string thumbDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/cliphist-thumbs"
    property var entries: []          // [{ id, text, image, size, kb, html }]
    property var thumbs: ({})         // id -> true when a thumbnail file exists
    property bool loading: false

    function refresh() { loading = true; lister.running = true; }

    // ---- reading the list (and which thumbnails exist) in one go ----
    Process {
        id: lister
        command: ["sh", "-c", 'mkdir -p "$1"; cliphist list; printf "\\036\\n"; ls "$1"', "sh", root.thumbDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("\x1e\n");
                const out = [];
                for (const line of (parts[0] || "").split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 1) continue;
                    const id = line.slice(0, tab), body = line.slice(tab + 1);
                    const bin = body.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
                    if (bin) out.push({ id: id, image: true, text: "", kb: bin[1], fmt: bin[2], size: bin[3] + "×" + bin[4] });
                    else out.push({ id: id, image: false, text: body,
                                    html: /^<meta http-equiv/i.test(body) && /<img/i.test(body) });
                }
                const t = {};
                for (const f of (parts[1] || "").split("\n")) if (f.endsWith(".png")) t[f.slice(0, -4)] = true;
                root.thumbs = t;
                root.entries = out;
                root.loading = false;
                root.cleanThumbs();
            }
        }
    }

    // ---- actions ----
    function copy(id) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist decode | wl-copy', "sh", id]);
    }
    function remove(id) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist delete; rm -f "$2/$1.png"', "sh", id, thumbDir]);
        entries = entries.filter(e => e.id !== id);
    }
    function wipe() {
        Quickshell.execDetached(["sh", "-c", 'cliphist wipe; rm -f "$1"/*.png', "sh", thumbDir]);
        entries = [];
        thumbs = ({});
    }
    // thumbnails of entries that no longer exist (deleted, or dropped by cliphist's limit)
    function cleanThumbs() {
        const ids = {};
        for (const e of entries) ids[e.id] = true;
        const gone = Object.keys(thumbs).filter(id => !ids[id]);
        if (gone.length) Quickshell.execDetached(["sh", "-c", 'cd "$1" && shift && for i; do rm -f "$i.png"; done', "sh", thumbDir].concat(gone));
    }

    // ---- pins ----
    readonly property string pinDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/tide-shell/clip-pins"
    readonly property var pins: pinIndex.pins            // newest first: [{ key, src, image, text, html, size, kb, fmt }]
    readonly property var pinnedSrc: {                    // cliphist id -> pin key, to show which history rows are pinned
        const m = {};
        for (const p of pins) m[p.src] = p.key;
        return m;
    }
    function pin(e) {
        if (pinnedSrc[e.id] || pinner.running) return;
        const key = String(Date.now());
        pinner.entry = Object.assign({}, e, { key: key, src: e.id });
        pinner.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s\\t\\n" "$2" | cliphist decode > "$1/$3.bin" && [ -s "$1/$3.bin" ] || { rm -f "$1/$3.bin"; exit 1; }; '
            + '[ "$4" = 1 ] && ffmpeg -loglevel quiet -y -i "$1/$3.bin" -vf "scale=\'min(256,iw)\':-2" -frames:v 1 "$1/$3.png"; exit 0',
            "sh", pinDir, e.id, key, e.image ? "1" : "0"];
        pinner.running = true;
    }
    Process {
        id: pinner
        property var entry: null
        onExited: code => {
            if (code !== 0 || !entry) { console.warn("clipboard: couldn't pin entry", entry ? entry.src : ""); return; }
            const e = entry;
            pinIndex.pins = [{ key: e.key, src: e.src, image: !!e.image, text: e.text || "", html: !!e.html,
                              size: e.size || "", kb: e.kb || "", fmt: e.fmt || "" }].concat(root.pins);
            entry = null;
        }
    }
    function unpin(key) {
        pinIndex.pins = pins.filter(p => p.key !== key);
        Quickshell.execDetached(["sh", "-c", 'rm -f "$1/$2.bin" "$1/$2.png"', "sh", pinDir, key]);
    }
    function copyPin(p) {
        const type = p.image ? ["--type", "image/" + (p.fmt || "png")] : [];
        Quickshell.execDetached(["sh", "-c", 'f="$1"; shift; exec wl-copy "$@" < "$f"', "sh", pinDir + "/" + p.key + ".bin"].concat(type));
    }
    // the folder is made first, so the index can always be written
    property bool pinDirReady: false
    Process {
        running: true
        command: ["mkdir", "-p", root.pinDir]
        onExited: root.pinDirReady = true
    }
    FileView {
        path: root.pinDirReady ? root.pinDir + "/pins.json" : ""
        printErrors: false     // a missing file is normal (handled below)
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // no file yet (nothing pinned so far) or it was deleted: no pins
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) pinIndex.pins = [];
            else console.warn("clipboard pins could not be read:", FileViewError.toString(err));
        }
        JsonAdapter {
            id: pinIndex
            property var pins: []
        }
    }

    // ---- thumbnails, on demand ----
    property var queue: []
    property var failed: ({})         // ids ffmpeg couldn't read: not retried
    function wantThumb(id) {
        if (thumbs[id] || failed[id] || queue.indexOf(id) >= 0) return;
        queue.push(id);
        batchTimer.restart();
    }
    Timer { id: batchTimer; interval: 40; onTriggered: root.nextBatch() }
    function nextBatch() {
        if (thumber.running || !queue.length) return;
        thumber.ids = queue.splice(0, 12);
        thumber.running = true;
    }
    Process {
        id: thumber
        property var ids: []
        command: ["sh", "-c", 'd="$1"; shift; for i; do printf "%s\\t\\n" "$i" | cliphist decode 2>/dev/null '
            + '| ffmpeg -loglevel quiet -y -f image2pipe -i - -vf "scale=\'min(256,iw)\':-2" -frames:v 1 "$d/$i.png" 2>/dev/null; '
            + '[ -s "$d/$i.png" ] && echo "$i"; done', "sh", root.thumbDir].concat(ids)
        stdout: SplitParser {
            onRead: line => { const t = Object.assign({}, root.thumbs); t[line.trim()] = true; root.thumbs = t; }
        }
        onExited: {
            for (const id of ids) if (!root.thumbs[id]) root.failed[id] = true;
            root.nextBatch();
        }
    }
}
