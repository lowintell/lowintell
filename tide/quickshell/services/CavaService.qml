pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Audio spectrum from cava (PipeWire input, raw ASCII output).
// cava only runs while something shows the visualizer AND music is playing,
// so it uses no CPU the rest of the time. Uses its own config file in
// $XDG_RUNTIME_DIR/tide-shell/; your ~/.config/cava is not touched.
Singleton {
    id: root

    readonly property int bars: Settings.media.visualizerBars
    // "Firefox only": cava captures Firefox's own output stream (PipeWire node "Firefox")
    // instead of everything sent to your speakers/headphones
    readonly property bool firefoxOnly: Settings.media.visualizerSource === "firefox"
    // In "Firefox only" mode, music from another player (mpv, Spotify...) can't be heard
    // anyway, so cava isn't started at all (and doesn't keep retrying)
    readonly property bool playerOk: !firefoxOnly || MediaService.identity.toLowerCase().indexOf("firefox") >= 0
    readonly property bool wanted: Settings.media.visualizer && MediaService.playing && playerOk && UiState.panel === "media"
    property var values: zeros(bars)
    readonly property bool running: proc.running
    signal frame()     // every cava frame; the spinning art steps on it so both redraw together

    function zeros(n) { const a = []; for (let i = 0; i < n; i++) a.push(0); return a; }

    // stereo output is already mirrored (left channel reversed, then right),
    // which makes a symmetric ring
    readonly property string conf: [
        "[general]",
        "bars = " + bars,
        "framerate = " + Settings.media.visualizerFps,
        "autosens = 1",
        "[input]",
        "method = pipewire",
        "source = " + (firefoxOnly ? "Firefox" : "auto"),
        "[output]",
        "method = raw",
        "raw_target = /dev/stdout",
        "data_format = ascii",
        "ascii_max_range = 1000",
        "bar_delimiter = 59",
        "frame_delimiter = 10",
        "channels = stereo",
        "[smoothing]",
        "noise_reduction = 70",
        ""
    ].join("\n")

    onWantedChanged: if (!wanted) { proc.running = false; values = zeros(bars); } else proc.running = true
    onConfChanged: {
        values = zeros(bars);
        if (proc.running) { proc.running = false; restart.start(); }
    }
    Timer { id: restart; interval: 100; onTriggered: if (root.wanted) proc.running = true }
    // Firefox only has an audio stream while it's playing (and may recreate it between
    // tracks); without one cava exits, so try again in a moment
    Timer { id: retry; interval: 2000; onTriggered: if (root.wanted && !proc.running) proc.running = true }
    // Firefox may swap its audio stream when the track changes, and cava (told not to wander
    // off to other sources) wouldn't follow: reconnect on every new song
    Connections {
        target: MediaService
        function onTitleChanged() {
            if (root.firefoxOnly && proc.running) { proc.running = false; restart.start(); }
        }
    }

    Process {
        id: proc
        // In Firefox-only mode PIPEWIRE_PROPS stops PipeWire from linking cava to the default
        // input (your microphone!) when Firefox has no stream: it stays unconnected and exits.
        command: ["sh", "-c", '[ -n "$3" ] && export PIPEWIRE_PROPS="$3"; printf "%s" "$1" > "$2" && exec cava -p "$2"', "sh",
            root.conf, Paths.runtime + "/cava.conf",
            root.firefoxOnly ? "{ node.dont-fallback = true node.dont-reconnect = true node.dont-move = true }" : ""]
        onExited: if (root.wanted) { root.values = root.zeros(root.bars); retry.restart(); }
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                const out = new Array(root.bars);
                const prev = root.values;
                let same = prev.length === root.bars;
                for (let i = 0; i < root.bars; i++) {
                    out[i] = (parseInt(parts[i]) || 0) / 1000;
                    if (same && Math.abs(out[i] - prev[i]) > 0.004) same = false;
                }
                // skip frames that look the same (silence, quiet passages): no redraw at all
                if (!same) root.values = out;
                root.frame();
            }
        }
        // "stream not connected" just means Firefox isn't making sound right now
        stderr: StdioCollector { onStreamFinished: if (text.trim() && !(root.firefoxOnly && text.indexOf("not connected") >= 0)) console.warn("cava:", text.trim()) }
    }
}
