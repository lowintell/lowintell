pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Event-driven: `nmcli monitor` sleeps until NetworkManager reports a change,
// then we re-read the status once. The Wi-Fi list is only fetched while the
// network view in quick settings is open.
Singleton {
    id: root

    property bool wifiEnabled: true
    property string kind: "none"   // wifi | ethernet | none
    property string name: ""
    readonly property bool connected: kind !== "none"
    readonly property string icon: kind === "ethernet" ? "lan" : kind === "wifi" ? "wifi" : wifiEnabled ? "wifi_find" : "wifi_off"

    // ---- Wi-Fi network list ----
    property var networks: []      // [{ ssid, signal, secure, active, known }]
    property bool scanning: false
    property string busySsid: ""   // network we're connecting to
    property string error: ""

    function refresh() { if (!status.running) status.running = true; }
    function setWifi(on) {
        toggler.command = ["nmcli", "radio", "wifi", on ? "on" : "off"];
        toggler.running = true;
        wifiEnabled = on;
    }
    function scan() {
        if (scanning) return;
        scanning = true;
        error = "";
        lister.running = true;    // show what's cached straight away...
        rescan.running = true;    // ...then ask the card for a fresh scan
    }
    function connectTo(ssid, password) {
        if (connector.running) return;
        error = "";
        busySsid = ssid;
        const net = networks.find(n => n.ssid === ssid);
        if (net && net.known && !password)
            connector.command = ["nmcli", "connection", "up", "id", ssid];
        else if (password)
            // password goes through stdin, not quickshell's own command line
            connector.command = ["sh", "-c", 'IFS= read -r pw; exec nmcli device wifi connect "$1" password "$pw"', "sh", ssid];
        else
            connector.command = ["nmcli", "device", "wifi", "connect", ssid];
        connector.pendingPassword = password || "";
        connector.running = true;
    }
    function disconnect() {
        if (kind !== "wifi" || !name) return;
        disconnector.command = ["nmcli", "connection", "down", "id", name];
        disconnector.running = true;
    }

    // nmcli -t escapes ":" inside fields as "\:"
    function splitTerse(line) {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (ch === "\\" && i + 1 < line.length) { cur += line[++i]; continue; }
            if (ch === ":") { out.push(cur); cur = ""; continue; }
            cur += ch;
        }
        out.push(cur);
        return out;
    }

    Process {
        id: monitor
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: debounce.restart() }
        onExited: restartMonitor.start()   // e.g. NetworkManager restarted
    }
    Timer { id: restartMonitor; interval: 5000; onTriggered: monitor.running = true }
    Timer { id: debounce; interval: 600; onTriggered: root.refresh() }

    Process {
        id: status
        running: true
        command: ["sh", "-c", "nmcli -t -f WIFI g; nmcli -t -f TYPE,STATE,CONNECTION device status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.wifiEnabled = lines[0] === "enabled";
                let kind = "none", name = "";
                for (let i = 1; i < lines.length; i++) {
                    const [type, state, conn] = root.splitTerse(lines[i]);
                    if (state !== "connected") continue;
                    if (type === "ethernet") { kind = "ethernet"; name = conn; break; }
                    if (type === "wifi" && kind === "none") { kind = "wifi"; name = conn; }
                }
                root.kind = kind;
                root.name = name;
            }
        }
    }
    Process { id: toggler; onExited: root.refresh() }

    Process {
        id: rescan
        command: ["nmcli", "device", "wifi", "rescan"]
        onExited: listAfterScan.start()   // results take a moment to arrive
    }
    Timer { id: listAfterScan; interval: 2500; onTriggered: lister.running = true }
    Process {
        id: lister
        command: ["sh", "-c", "nmcli -t -f NAME,TYPE connection show; echo ---; nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [savedPart, listPart] = text.split("---\n");
                const known = (savedPart || "").split("\n").map(l => root.splitTerse(l))
                    .filter(f => f[1] === "802-11-wireless").map(f => f[0]);
                const best = {};
                (listPart || "").split("\n").forEach(l => {
                    const [inUse, ssid, signal, security] = root.splitTerse(l);
                    if (!ssid) return;
                    const n = { ssid: ssid, signal: parseInt(signal) || 0, secure: !!security && security !== "--",
                                active: inUse === "*", known: known.indexOf(ssid) >= 0 };
                    const prev = best[ssid];
                    if (!prev || n.active || (!prev.active && n.signal > prev.signal)) best[ssid] = n;
                });
                root.networks = Object.values(best).sort((a, b) =>
                    (b.active - a.active) || (b.known - a.known) || (b.signal - a.signal));
                if (!rescan.running && !listAfterScan.running) root.scanning = false;
            }
        }
    }

    Process {
        id: connector
        property string pendingPassword: ""
        stdinEnabled: true
        onStarted: if (pendingPassword) { write(pendingPassword + "\n"); pendingPassword = ""; }
        stderr: StdioCollector { id: connErr }
        onExited: code => {
            if (code !== 0) {
                const msg = connErr.text.trim().split("\n").pop() || "Could not connect";
                root.error = msg.replace(/^Error:\s*/, "");
            }
            root.busySsid = "";
            root.refresh();
            lister.running = true;
        }
    }
    Process { id: disconnector; onExited: { root.refresh(); lister.running = true; } }
}
