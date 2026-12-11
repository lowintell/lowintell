pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Read on demand (when quick settings opens), written with brightnessctl.
Singleton {
    id: root

    property real value: 0.5
    property bool available: false

    function refresh() { if (!reader.running) reader.running = true; }
    function set(v) {
        v = Math.max(0.01, Math.min(1, v));
        value = v;
        writer.command = ["brightnessctl", "-q", "set", Math.round(v * 100) + "%"];
        writer.running = true;
    }

    Process {
        id: reader
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");   // name,class,current,percent,max
                if (f.length >= 5) { root.available = true; root.value = parseInt(f[2]) / parseInt(f[4]); }
            }
        }
    }
    Process { id: writer }
}
