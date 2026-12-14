pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// App launcher logic: search, most-used ranking, calculator, and icons from a chosen icon theme.
// Quickshell can only pick the icon theme at startup, so for the theme picker the launcher looks
// icons up itself: chosen theme first, then hicolor/pixmaps (where apps put their own icons),
// then Quickshell's normal lookup. Only the icons apps actually use are indexed.
Singleton {
    id: root

    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay)
                                                                  .sort((a, b) => a.name.localeCompare(b.name))

    // ---- search ----
    // higher = better. Matches in the name beat generic name/keywords; most-used apps get a boost.
    function score(a, q) {
        const n = a.name.toLowerCase();
        let s = 0;
        if (n === q) s = 1000;
        else if (n.startsWith(q)) s = 800;
        else if (n.split(/[\s\-_.]+/).some(w => w.startsWith(q))) s = 600;
        else if (n.indexOf(q) >= 0) s = 450;
        else if (initials(n).startsWith(q) && q.length > 1) s = 400;
        else if ((a.genericName || "").toLowerCase().indexOf(q) >= 0) s = 300;
        else if ((a.keywords || []).some(k => k.toLowerCase().startsWith(q))) s = 250;
        else if ((a.id || "").toLowerCase().indexOf(q) >= 0) s = 200;
        else if ((a.comment || "").toLowerCase().indexOf(q) >= 0) s = 120;
        else { const f = fuzzy(n, q); if (f > 0) s = f; }
        if (s > 0) s += Math.min(150, uses(a) * 15);
        return s;
    }
    function initials(n) { return n.split(/[\s\-_.]+/).map(w => w[0] || "").join(""); }
    // letters in order with gaps ("hrc" → "heroic"): up to ~100, fewer for bigger gaps
    function fuzzy(n, q) {
        let i = 0, gaps = 0, last = -1;
        for (const c of q) {
            const j = n.indexOf(c, i);
            if (j < 0) return 0;
            if (last >= 0) gaps += j - last - 1;
            last = j; i = j + 1;
        }
        return Math.max(1, 100 - gaps * 4);
    }
    function search(query) {
        const q = query.trim().toLowerCase();
        if (!q) return apps.slice().sort((a, b) => uses(b) - uses(a) || a.name.localeCompare(b.name));
        return apps.map(a => ({ a: a, s: score(a, q) })).filter(x => x.s > 0)
                   .sort((x, y) => y.s - x.s || x.a.name.localeCompare(y.a.name)).map(x => x.a);
    }

    // ---- calculator: only digits and operators, so evaluating it is safe ----
    function calc(query) {
        const q = query.trim().replace(/^=\s*/, "");
        if (!/^[0-9+\-*/%^().,\s]+$/.test(q) || !/[0-9]/.test(q) || !/[+\-*/%^]/.test(q.replace(/^\s*-/, ""))) return "";
        try {
            const v = Function('"use strict"; return (' + q.replace(/,/g, ".").replace(/\^/g, "**") + ");")();
            if (typeof v !== "number" || !isFinite(v)) return "";
            return String(Number(v.toPrecision(12)));
        } catch (e) { return ""; }
    }

    // ---- shutdown: shown when the search looks like it ----
    function wantsShutdown(query) {
        const q = query.trim().toLowerCase();
        return q.length >= 3 && ["shut down", "shutdown", "power off", "poweroff", "turn off"].some(w => w.startsWith(q));
    }
    function shutdown() { Quickshell.execDetached(["sh", "-c", "loginctl poweroff || poweroff"]); }

    // ---- launching + usage counts (~/.local/share/tide-shell/launcher.json) ----
    function launch(a) {
        const c = Object.assign({}, usage.counts);
        c[a.id] = (c[a.id] || 0) + 1;
        usage.counts = c;
        // Quickshell's execute() ignores "run in terminal" (btop, nvim...), so those go through kitty
        if (a.runInTerminal) Quickshell.execDetached(["kitty", "-e"].concat(a.command));
        else a.execute();
    }
    function uses(a) { return usage.counts[a.id] || 0; }

    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/tide-shell"
    property bool dataReady: false
    Process { running: true; command: ["mkdir", "-p", root.dataDir]; onExited: root.dataReady = true }
    FileView {
        path: root.dataReady ? root.dataDir + "/launcher.json" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: usage
            property var counts: ({})
        }
    }

    // ---- icon themes ----
    property var themes: []          // [{ name, title, path, inherits: [] }] installed themes that have icons
    readonly property string theme: Settings.ready ? Settings.launcher.iconTheme : ""
    // "" (System) is Adwaita, which is what Quickshell uses; indexing it too means its
    // fallbacks (AdwaitaLegacy) work like they do in rofi
    readonly property string lookTheme: theme || "Adwaita"
    property var iconMap: ({})       // icon name -> file, for the chosen theme
    property string indexedTheme: ""

    function iconFor(a) {
        const n = a.icon || "";
        if (!n) return "";
        if (n.startsWith("/")) return "file://" + n;
        if (iconMap[n]) return "file://" + iconMap[n];
        return Quickshell.iconPath(n, true);
    }

    // called when the launcher opens: list themes, (re)index the chosen one if needed
    function prepare() {
        if (!themeLister.running) themeLister.running = true;
        reindex();
    }
    // the theme, then what it inherits from (and so on), like icon lookups normally work
    // (Once froze the shell: shift() sat inside find()'s callback, which never runs while the
    // theme list is still empty, so the loop never ended. Now: one shift per step, and a cap.)
    function chain(name) {
        const out = [], todo = [name];
        if (!themes.length) return out;
        for (let guard = 0; todo.length && guard < 32; guard++) {
            const next = todo.shift();
            const t = themes.find(x => x.name === next);
            if (!t || out.indexOf(t.path) >= 0) continue;
            out.push(t.path);
            for (const i of t.inherits) todo.push(i);
        }
        return out;
    }
    function reindex() {
        if (indexedTheme === lookTheme + "|" + apps.length || indexer.running) return;
        const dirs = chain(lookTheme);
        if (!dirs.length) { if (themes.length) iconMap = ({}); return; }   // waits for the theme list
        const names = apps.map(a => a.icon || "").filter(n => n && !n.startsWith("/"));
        indexer.key = lookTheme + "|" + apps.length;
        // rank = position: the theme and what it inherits, then hicolor, then pixmaps
        indexer.command = ["sh", "-c", 'names="$1"; shift; r=0; for d; do '
            + '[ -d "$d" ] && find -L "$d" \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null | sed "s|^|$r\t|"; r=$((r+1)); done '
            + '| awk -F "\t" -v names="$names" \'BEGIN { n = split(names, a, "\\n"); for (i = 1; i <= n; i++) want[a[i]] = 1 } '
            + '{ f = $2; sub(/.*\\//, "", f); sub(/\\.(svg|png)$/, "", f); if (f in want) print }\'',
            "sh", names.join("\n")].concat(dirs, ["/usr/share/icons/hicolor", root.dataDirHome + "/icons/hicolor", "/usr/share/pixmaps"]);
        indexer.running = true;
    }
    readonly property string dataDirHome: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share"))
    onLookThemeChanged: reindex()
    onThemesChanged: reindex()

    // best file for a name: lowest rank (theme before fallbacks), then scalable, then the biggest size
    function sizeScore(path) {
        if (path.indexOf("/scalable/") >= 0) return 1000;
        const m = path.match(/\/(\d+)(?:x\d+)?(@2x)?\//);
        return m ? Number(m[1]) * (m[2] ? 2 : 1) : 1;
    }
    Process {
        id: indexer
        property string key: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const best = {};
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 0) continue;
                    const rank = Number(line.slice(0, tab)), path = line.slice(tab + 1);
                    const name = path.slice(path.lastIndexOf("/") + 1).replace(/\.(svg|png)$/, "");
                    const s = sizeScore(path), b = best[name];
                    if (!b || rank < b.rank || (rank === b.rank && s > b.s)) best[name] = { rank: rank, s: s, path: path };
                }
                const m = {};
                for (const n in best) m[n] = best[n].path;
                root.iconMap = m;
                root.indexedTheme = indexer.key;
                // the theme was changed again while indexing: do the new one (once, after this run)
                if (root.indexedTheme !== root.lookTheme + "|" + root.apps.length) Qt.callLater(root.reindex);
            }
        }

    }
    Process {
        id: themeLister
        command: ["sh", "-c", 'for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do for t in "$d"/*/; do '
            + 'i="$t/index.theme"; [ -f "$i" ] && grep -q "^Directories=" "$i" || continue; '
            + 'printf "%s\\t%s\\t%s\\t%s\\n" "$(basename "$t")" "$(grep -m1 "^Name=" "$i" | cut -d= -f2-)" "${t%/}" "$(grep -m1 "^Inherits=" "$i" | cut -d= -f2-)"; done; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}, out = [];
                for (const line of text.split("\n")) {
                    const p = line.split("\t");
                    if (p.length < 3 || seen[p[0]] || p[0] === "hicolor") continue;   // hicolor is the fallback, not a look
                    seen[p[0]] = true;
                    out.push({ name: p[0], title: p[1] || p[0], path: p[2],
                               inherits: (p[3] || "").split(",").map(x => x.trim()).filter(x => x && x !== "hicolor") });
                }
                root.themes = out.sort((a, b) => a.title.localeCompare(b.title));
            }
        }
    }
}
