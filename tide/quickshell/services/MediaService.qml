pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.config

// Native MPRIS (D-Bus). Prefers the configured player (Firefox by default).
Singleton {
    id: root

    property var pinned: null
    readonly property var players: Mpris.players.values
    readonly property var player: pick(players, pinned, Settings.media.preferredPlayer)

    function isPreferred(p, pref) {
        if (!pref) return false;
        const s = ((p.identity || "") + " " + (p.desktopEntry || "") + " " + (p.dbusName || "")).toLowerCase();
        return s.indexOf(pref.toLowerCase()) >= 0;
    }
    function pick(list, pin, pref) {
        if (pin && list.indexOf(pin) >= 0) return pin;
        const preferred = list.filter(p => isPreferred(p, pref));
        const pool = preferred.length ? preferred : list;
        for (let i = 0; i < pool.length; i++) if (pool[i].isPlaying) return pool[i];
        for (let i = 0; i < list.length; i++) if (list[i].isPlaying) return list[i];
        return pool.length ? pool[0] : null;
    }

    readonly property bool active: player !== null
    readonly property bool playing: player ? player.isPlaying : false
    readonly property string title: player ? (player.trackTitle || player.identity || "") : ""
    readonly property string artist: player ? (player.trackArtist || "") : ""
    readonly property string album: player ? (player.trackAlbum || "") : ""
    readonly property string identity: player ? player.identity : ""
    readonly property real length: player && player.lengthSupported ? player.length : 0
    readonly property real position: player && player.positionSupported ? player.position : 0
    readonly property bool canSeek: player ? player.canSeek : false
    readonly property bool canNext: player ? player.canGoNext : false
    readonly property bool canPrev: player ? player.canGoPrevious : false

    // ---------- album art ----------
    readonly property string artUrl: player ? (player.trackArtUrl || "") : ""
    property string art: ""
    onArtUrlChanged: artTimer.restart()
    onPlayerChanged: artTimer.restart()
    Timer { id: artTimer; interval: 120; onTriggered: root.fetchArt() }

    function fetchArt() {
        artProc.running = false;
        if (!artUrl) { art = ""; return; }
        if (artUrl.startsWith("file://")) {
            artProc.command = ["sh", Paths.scripts + "/firefox-art.sh", artUrl, Paths.runtime + "/art"];
            artProc.running = true;
        } else {
            art = artUrl; // other players: let Qt load it directly
        }
    }
    Process {
        id: artProc
        stdout: StdioCollector {
            onStreamFinished: { const t = text.trim(); root.art = t ? "file://" + t : ""; }
        }
    }

    // ---------- controls ----------
    function toggle() { if (player && player.canTogglePlaying) player.togglePlaying(); }
    function next() { if (player && player.canGoNext) player.next(); }
    function previous() { if (player && player.canGoPrevious) player.previous(); }
    function seek(sec) { if (player && player.canSeek) player.position = Math.max(0, Math.min(length, sec)); }
    function cycle() {
        if (players.length < 2) return;
        pinned = players[(players.indexOf(player) + 1) % players.length];
    }
    function fmt(sec) {
        const s = Math.max(0, Math.floor(sec));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // MPRIS doesn't push position updates; refresh only while something shows the progress bar.
    property int progressViewers: 0
    Timer {
        running: root.playing && root.progressViewers > 0
        interval: 1000
        repeat: true
        onTriggered: if (root.player) root.player.positionChanged()
    }

    IpcHandler {
        target: "media"
        function toggle(): void { root.toggle(); }
        function next(): void { root.next(); }
        function previous(): void { root.previous(); }
    }
}
