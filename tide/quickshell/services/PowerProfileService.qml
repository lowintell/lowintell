pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Power profiles through tuned (tuned-adm). Which tuned profile each button
// uses is set in Settings → General → Power profiles.
Singleton {
    id: root

    property string active: ""        // tuned profile name currently active
    property bool available: true
    property string error: ""
    readonly property var profiles: [
        { key: "saver", label: "Saver", icon: "eco", tuned: Settings.power.saver },
        { key: "balanced", label: "Balanced", icon: "balance", tuned: Settings.power.balanced },
        { key: "performance", label: "Performance", icon: "bolt", tuned: Settings.power.performance }
    ]
    readonly property string current: {
        const p = profiles.find(x => x.tuned === active);
        return p ? p.key : "";
    }

    function refresh() { if (!reader.running) reader.running = true; }
    function set(key) {
        const p = profiles.find(x => x.key === key);
        if (!p || setter.running) return;
        error = "";
        active = p.tuned;   // optimistic; corrected by refresh() afterwards
        setter.command = ["tuned-adm", "profile", p.tuned];
        setter.running = true;
    }

    Process {
        id: reader
        running: true
        command: ["tuned-adm", "active"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/Current active profile:\s*(\S+)/);
                root.active = m ? m[1] : "";
            }
        }
        onExited: code => root.available = code !== 127
    }
    Process {
        id: setter
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().split("\n").pop() }
        onExited: root.refresh()
    }

    IpcHandler {
        target: "power"
        function set(key: string): void { root.set(key); }
        function current(): string { return root.current || root.active; }
    }
}
