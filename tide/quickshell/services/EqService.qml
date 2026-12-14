pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config

// Equalizer for Firefox only.
// A small separate PipeWire filter ("Tide EQ", node tide_eq) does the EQ; only Firefox's
// playback streams are pointed at it (PipeWire's target.object metadata), and the EQ passes
// the sound on to your normal output. Nothing else is touched and no PipeWire/WirePlumber
// config files change. The filter runs as its own process, so reloading the shell doesn't
// interrupt the music; turning the EQ off first moves Firefox back, then stops the filter
// (stopping it first would make Firefox pause, like unplugged headphones).
Singleton {
    id: root

    readonly property var freqs: [31, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    readonly property var presets: ({
        flat:     [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        bass:     [6, 5.5, 4.5, 2.5, 0.5, 0, 0, 0, 0, 0],
        treble:   [0, 0, 0, 0, 0, 0.5, 2, 3.5, 5, 6],
        vocal:    [-2, -2, -1, 0, 1.5, 3.5, 3.5, 2, 0, -1],
        loudness: [5, 4, 2, 0, -1, -1, 0, 1.5, 3.5, 4.5],
        slowed:   [4, 4.5, 3, 1, 0, -0.5, -0.5, 0.5, 1.5, 1]
    })
    readonly property var presetNames: [["flat", "Flat"], ["bass", "Bass"], ["treble", "Treble"],
        ["vocal", "Vocal"], ["loudness", "Loudness"], ["slowed", "Slowed + reverb"]]

    readonly property bool enabled: Settings.ready && Settings.media.eqEnabled
    // While a slider is being dragged the values live here and are saved to settings.json
    // once, shortly after you let go (saving writes the file, so not on every mouse move).
    property var liveGains: null
    readonly property var gains: liveGains ?? Settings.media.eqGains
    readonly property string preset: liveGains ? "custom" : Settings.media.eqPreset
    // Boosts are offset by turning the whole thing down, so they never clip/distort.
    // Neighbouring bands overlap (+6 and +5.5 next to each other add up to ~+9 dB), so this
    // uses the real combined curve's highest point, not just the biggest slider.
    readonly property real preamp: -Math.max(0, peakGain(gains))

    // Combined response of all bands in dB at freq f (RBJ cookbook biquads at 48 kHz).
    // Shelves are computed both as Q=1 and as slope=1 and the louder one is used, so the
    // estimate errs on the safe (quieter) side whichever way PipeWire interprets the shelf Q.
    function bandDb(type, f0, g, f, slopeForm) {
        if (!g) return 0;
        const fs = 48000, A = Math.pow(10, g / 40), w0 = 2 * Math.PI * f0 / fs, c = Math.cos(w0);
        const al = slopeForm ? Math.sin(w0) / 2 * Math.SQRT2 : Math.sin(w0) / 2;   // Q = 1 / S = 1
        const sA = 2 * Math.sqrt(A) * al;
        let b0, b1, b2, a0, a1, a2;
        if (type === "peak") { b0 = 1 + al * A; b1 = -2 * c; b2 = 1 - al * A; a0 = 1 + al / A; a1 = -2 * c; a2 = 1 - al / A; }
        else if (type === "low") {
            b0 = A * ((A + 1) - (A - 1) * c + sA); b1 = 2 * A * ((A - 1) - (A + 1) * c); b2 = A * ((A + 1) - (A - 1) * c - sA);
            a0 = (A + 1) + (A - 1) * c + sA; a1 = -2 * ((A - 1) + (A + 1) * c); a2 = (A + 1) + (A - 1) * c - sA;
        } else {
            b0 = A * ((A + 1) + (A - 1) * c + sA); b1 = -2 * A * ((A - 1) + (A + 1) * c); b2 = A * ((A + 1) + (A - 1) * c - sA);
            a0 = (A + 1) - (A - 1) * c + sA; a1 = 2 * ((A - 1) - (A + 1) * c); a2 = (A + 1) - (A - 1) * c - sA;
        }
        const w = 2 * Math.PI * f / fs, c1 = Math.cos(w), s1 = Math.sin(w), c2 = Math.cos(2 * w), s2 = Math.sin(2 * w);
        const nr = b0 + b1 * c1 + b2 * c2, ni = b1 * s1 + b2 * s2, dr = a0 + a1 * c1 + a2 * c2, di = a1 * s1 + a2 * s2;
        return 10 * Math.log10((nr * nr + ni * ni) / (dr * dr + di * di));
    }
    function peakGain(g) {
        if (!g || !g.some(v => v > 0)) return 0;
        let peak = 0;
        for (const slopeForm of [false, true]) {
            for (let k = 0; k <= 120; k++) {
                const f = 20 * Math.pow(1000, k / 120);      // 20 Hz .. 20 kHz
                let db = 0;
                for (let i = 0; i < freqs.length; i++)
                    db += bandDb(i === 0 ? "low" : i === freqs.length - 1 ? "high" : "peak", freqs[i], g[i] || 0, f, slopeForm);
                peak = Math.max(peak, db);
            }
        }
        return Math.round(peak * 10) / 10;
    }
    readonly property string conf: Paths.runtime + "/tide-eq.conf"

    // ---- PipeWire objects ----
    readonly property var nodes: Pipewire.nodes.values
    readonly property var eqNode: nodes.find(n => n.name === "tide_eq") ?? null
    // Firefox playback streams (properties are only filled in for tracked objects)
    readonly property var firefoxCandidates: nodes.filter(n => n.isStream && (n.name || "").toLowerCase().indexOf("firefox") >= 0)
    PwObjectTracker { objects: root.firefoxCandidates }
    readonly property var firefoxStreams: firefoxCandidates.filter(n => (n.properties["media.class"] || "") === "Stream/Output/Audio")
    readonly property bool active: enabled && eqNode !== null
    readonly property int routedCount: active ? firefoxStreams.length : 0

    function setGain(i, db) {
        const g = gains.slice();
        const v = Math.max(-12, Math.min(12, Math.round(db * 2) / 2));
        if (g[i] === v) return;
        g[i] = v;
        liveGains = g;
        saveTimer.restart();
    }
    function usePreset(id) {
        if (!presets[id]) return;
        saveTimer.stop();
        liveGains = null;
        Settings.media.eqGains = presets[id].slice();
        Settings.media.eqPreset = id;
    }
    Timer {
        id: saveTimer
        interval: 500
        onTriggered: {
            if (!root.liveGains) return;
            Settings.media.eqGains = root.liveGains;
            Settings.media.eqPreset = "custom";
            root.liveGains = null;
        }
    }

    // ---- the filter process ----
    function config() {
        const nodes = ['{ type = builtin name = pre label = mixer control = { "Gain 1" = ' + Math.pow(10, preamp / 20).toFixed(4) + ' } }'];
        const links = ['{ output = "pre:Out" input = "b1:In" }'];
        for (let i = 0; i < freqs.length; i++) {
            const label = i === 0 ? "bq_lowshelf" : i === freqs.length - 1 ? "bq_highshelf" : "bq_peaking";
            nodes.push('{ type = builtin name = b' + (i + 1) + ' label = ' + label + ' control = { "Freq" = ' + freqs[i]
                + ' "Q" = 1.0 "Gain" = ' + (gains[i] || 0).toFixed(1) + ' } }');
            if (i > 0) links.push('{ output = "b' + i + ':Out" input = "b' + (i + 1) + ':In" }');
        }
        return [
            "context.properties = { log.level = 0 }",
            "context.spa-libs = { audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }",
            "context.modules = [",
            "  { name = libpipewire-module-rt flags = [ ifexists nofail ] }",
            "  { name = libpipewire-module-protocol-native }",
            "  { name = libpipewire-module-client-node }",
            "  { name = libpipewire-module-adapter }",
            "  { name = libpipewire-module-filter-chain",
            "    args = {",
            '      node.description = "Tide EQ (Firefox)"',
            '      media.name = "Tide EQ"',
            "      filter.graph = {",
            "        nodes = [ " + nodes.join("\n          ") + " ]",
            "        links = [ " + links.join("\n          ") + " ]",
            '        inputs = [ "pre:In 1" ]',
            '        outputs = [ "b' + freqs.length + ':Out" ]',
            "      }",
            "      audio.channels = 2",
            "      audio.position = [ FL FR ]",
            // no priority.session (filter-chain drops it anyway): it counts as 0, so WirePlumber
            // never picks the EQ as the default output over real devices (~1000)
            '      capture.props = { node.name = "tide_eq" media.class = Audio/Sink node.passive = true }',
            '      playback.props = { node.name = "tide_eq_out" node.passive = true stream.dont-remix = true }',
            "    }",
            "  }",
            "]", ""
        ].join("\n");
    }
    function start(fresh) {
        // writes the config and starts the filter unless one is already running (e.g. after a
        // shell reload, so the music isn't interrupted). fresh: replace a running one first,
        // for when it's running but not connected (it stays alive if PipeWire restarts).
        Quickshell.execDetached(["sh", "-c", (fresh ? 'pkill -f "^pipewire -c $2$"; sleep 0.3; ' : '')
            + 'printf "%s" "$1" > "$2" && { pgrep -f "^pipewire -c $2$" >/dev/null || exec pipewire -c "$2"; }',
            "sh", config(), conf]);
    }
    property bool stopping: false
    function stop() {
        stopping = true;
        // move Firefox back to the normal output first...
        for (const n of firefoxStreams) Quickshell.execDetached(["pw-metadata", "-d", String(n.id), "target.object"]);
        routed = ({});
        stopTimer.restart();
    }
    // ...then stop the filter
    Timer { id: stopTimer; interval: 600; onTriggered: { Quickshell.execDetached(["pkill", "-f", "^pipewire -c " + root.conf + "$"]); root.stopping = false; } }

    onEnabledChanged: {
        if (enabled) {
            // switched back on before the old filter was stopped: keep it instead of killing it
            stopTimer.stop();
            stopping = false;
            start();
        } else stop();
    }
    Component.onCompleted: if (enabled) start()

    // EQ missing for 3 s while it should be on (PipeWire restarted, or it crashed): start a
    // fresh one. Only runs while it's missing.
    Timer { interval: 3000; repeat: true; running: root.enabled && !root.eqNode && !root.stopping; onTriggered: root.start(true) }

    // ---- routing Firefox ----
    property var routed: ({})       // node id -> true
    function route() {
        if (!active) return;
        const next = {};
        for (const n of firefoxStreams) {
            next[n.id] = true;
            if (!routed[n.id]) Quickshell.execDetached(["pw-metadata", String(n.id), "target.object", "tide_eq"]);
        }
        routed = next;
    }
    onFirefoxStreamsChanged: route()
    // (re)connected: set the values and point Firefox at it again (a new EQ may have a new id)
    onActiveChanged: if (active) { applyGains(); routed = ({}); route(); }

    // ---- live gain changes ----
    function applyGains() {
        if (!eqNode) return;
        const p = ['"pre:Gain 1" ' + Math.pow(10, preamp / 20).toFixed(4)];
        for (let i = 0; i < freqs.length; i++) p.push('"b' + (i + 1) + ':Gain" ' + (gains[i] || 0).toFixed(1));
        Quickshell.execDetached(["pw-cli", "set-param", String(eqNode.id), "Props", "{ params = [ " + p.join(" ") + " ] }"]);
    }
    onGainsChanged: if (active) applyTimer.restart()
    Timer { id: applyTimer; interval: 40; onTriggered: root.applyGains() }
}
