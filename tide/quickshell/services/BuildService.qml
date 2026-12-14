pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Follows Portage's log (/var/log/emerge.log, readable through the `portage` group) to show
// what emerge is doing: package N of M, its phase, how long it's been going, and how long it
// usually takes (from qlop). Nothing is polled: `tail -F` wakes the shell only when emerge
// writes a line. Sends a notification when an update finishes or fails.
Singleton {
    id: root
    readonly property bool enabled: Settings.ready && Settings.modules.dashboard
        && (Settings.dashboard.buildNotify || Settings.dashboard.cards.some(c => c.id === "build" && c.on))
    readonly property string logFile: "/var/log/emerge.log"

    property bool readable: true
    // what the card shows (a fresh object on every change, so bindings update)
    property var now: null      // running session, or null
    property var last: null     // last session that built something
    property real lastSync: 0   // unix seconds of the last `emerge --sync`

    readonly property bool busy: now !== null && (now.started > 0 || now.sync !== "")

    // ---- parsing ----
    property var cur: null      // session being read (internal, mutable)
    property var avgCache: ({})

    function newSession(t) {
        return { start: t, command: "", total: 0, done: 0, started: 0, active: {}, recent: [], sync: "", synced: 0 };
    }
    function pkgName(atom) { return atom.replace(/-\d[^-]*(-r\d+)?$/, ""); }
    readonly property var phases: ({ "Cleaning": "Preparing", "Compiling/Merging": "Compiling", "Merging": "Installing",
        "Merging Binary": "Installing binary", "Post-Build Cleaning": "Cleaning up" })

    function parse(line, live) {
        const m = line.match(/^(\d+):\s+(.*)$/);
        if (!m) return;
        const t = +m[1], msg = m[2];
        let r;
        if (msg.startsWith("Started emerge on")) { cur = newSession(t); return; }
        if (!cur) return;
        if ((r = msg.match(/^\*\*\* emerge (.*)$/))) cur.command = r[1];
        else if ((r = msg.match(/^>>> emerge \((\d+) of (\d+)\) (\S+) to /))) {
            cur.total = +r[2]; cur.started++;
            cur.active[r[1]] = { atom: r[3], index: +r[1], start: t, phase: "Preparing" };
            if (live) wantAvg(r[3]);
        }
        else if ((r = msg.match(/^=== \((\d+) of \d+\) (Post-Build Cleaning|Compiling\/Merging|Merging Binary|Merging|Cleaning) \(/))) {
            const a = cur.active[r[1]];
            if (a) a.phase = phases[r[2]] || r[2];
        }
        else if ((r = msg.match(/^::: completed emerge \((\d+) of \d+\) (\S+)/))) {
            const a = cur.active[r[1]];
            cur.recent.unshift({ atom: r[2], secs: a ? t - a.start : 0, at: t });
            cur.recent = cur.recent.slice(0, 6);
            delete cur.active[r[1]];
            cur.done++;
        }
        else if ((r = msg.match(/^>>> Syncing repository '([^']+)'/))) cur.sync = r[1];
        else if (msg.startsWith("=== Sync completed")) { cur.sync = ""; cur.synced++; }
        else if (msg === "*** exiting successfully.") finish(t, 0, live);
        else if ((r = msg.match(/^\*\*\* exiting unsuccessfully with status '(\d+)'/))) finish(t, +r[1], live);
        else if (msg === "*** terminating.") { if (cur && cur.end === undefined) finish(t, 0, false); cur = null; }
        else return;
        if (live) publish();
    }

    function finish(t, code, live) {
        if (!cur) return;
        cur.end = t;
        if (cur.synced > 0) lastSync = t;
        if (cur.started > 0) {
            const failed = Object.values(cur.active).map(a => a.atom);
            last = { start: cur.start, end: t, code: code, total: cur.total, done: cur.done,
                command: cur.command, recent: cur.recent, failed: failed[0] || "" };
            if (live) notifyDone(last);
        }
        cur.active = {}; cur.sync = "";
    }

    function publish() {
        if (!cur || cur.end !== undefined) { now = null; return; }
        const act = Object.values(cur.active).sort((a, b) => a.index - b.index)
            .map(a => ({ atom: a.atom, index: a.index, start: a.start, phase: a.phase, avg: avgCache[pkgName(a.atom)] ?? -1 }));
        now = { start: cur.start, command: cur.command, total: cur.total, done: cur.done, started: cur.started,
            active: act, recent: cur.recent.slice(), sync: cur.sync };
        if (busy) liveCheck.start(); else liveCheck.stop();
    }

    function notifyDone(s) {
        if (!Settings.dashboard.buildNotify || s.code === 130) return;   // 130 = you pressed Ctrl+C
        const took = duration(s.end - s.start);
        if (s.code === 0)
            Quickshell.execDetached(["notify-send", "-a", "Portage",
                "Update finished", s.done + (s.done === 1 ? " package" : " packages") + " in " + took]);
        else
            Quickshell.execDetached(["notify-send", "-a", "Portage", "-u", "critical",
                "Update failed", (s.failed ? s.failed + " failed" : "emerge stopped with status " + s.code)
                + " after " + s.done + " of " + s.total + " packages. Open the dashboard (SUPER+D) for the log path."]);
    }

    // "3h 12m", "4m 05s", "38s"
    function duration(sec) {
        sec = Math.max(0, Math.round(sec));
        const h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), s = sec % 60;
        if (h) return h + "h " + m + "m";
        if (m) return m + "m " + String(s).padStart(2, "0") + "s";
        return s + "s";
    }
    function buildLog(atom) { return "/var/tmp/portage/" + atom + "/temp/build.log"; }

    // ---- average build times (qlop), one lookup at a time ----
    property var avgQueue: []
    function wantAvg(atom) {
        const pn = pkgName(atom);
        if (avgCache[pn] !== undefined || avgQueue.indexOf(pn) >= 0) return;
        avgQueue = avgQueue.concat([pn]);
        nextAvg();
    }
    function nextAvg() {
        if (qlop.running || avgQueue.length === 0) return;
        qlop.pn = avgQueue[0];
        avgQueue = avgQueue.slice(1);
        qlop.command = ["qlop", "-a", "-M", qlop.pn];
        qlop.running = true;
    }
    Process {
        id: qlop
        property string pn
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/:\s*(\d+) average/);
                const c = Object.assign({}, root.avgCache);
                c[qlop.pn] = m ? +m[1] : 0;          // 0 = never built before
                root.avgCache = c;
                root.publish();
            }
        }
        onExited: root.nextAvg()
    }

    // ---- reading the log ----
    // 1. the recent past (to know whether emerge is running right now, and the last run)
    Process {
        id: history
        command: ["tail", "-n", "4000", root.logFile]
        running: root.enabled
        stdout: StdioCollector {
            onStreamFinished: {
                root.cur = null;
                for (const line of text.split("\n")) root.parse(line, false);
                root.publish();
                if (root.now) {
                    for (const a of root.now.active) root.wantAvg(a.atom);
                    liveCheck.misses = 0; liveCheck.check();
                }
                follow.running = true;
            }
        }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) { root.readable = false; console.warn("build monitor:", text.trim()); } }
        onExited: code => { if (code === 0) root.readable = true; }
    }
    // 2. then every new line as emerge writes it
    Process {
        id: follow
        command: ["tail", "-n", "0", "-F", root.logFile]
        running: false
        stdout: SplitParser { onRead: line => root.parse(line, true) }
    }
    onEnabledChanged: if (!enabled) { follow.running = false; liveCheck.stop(); now = null; }

    // If emerge was killed (or the laptop rebooted mid-build) the log never says so:
    // while a build looks active, check every 20s that an emerge process still exists.
    Timer {
        id: liveCheck
        property int misses: 0
        interval: 20000; repeat: true
        onTriggered: check()
        function check() { if (!alive.running) alive.running = true; }
    }
    Process {
        id: alive
        command: ["pgrep", "-f", "/emerge( |$)"]
        onExited: code => {
            if (code === 0) { liveCheck.misses = 0; return; }
            if (++liveCheck.misses < 2 || !root.cur) { if (root.cur) liveCheck.start(); return; }
            // gone without a word in the log
            const s = root.cur;
            if (s.started > 0)
                root.last = { start: s.start, end: Date.now() / 1000, code: -1, total: s.total, done: s.done,
                    command: s.command, recent: s.recent, failed: Object.values(s.active).map(a => a.atom)[0] || "" };
            root.cur = null; root.publish(); liveCheck.stop();
        }
    }
}
