pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// CPU, memory, temperature, fan, disk and uptime, read straight from /proc and /sys
// (no programs started). Only polls while something is watching (viewers > 0),
// so it costs nothing while the dashboard is closed.
Singleton {
    id: root
    property int viewers: 0
    readonly property bool active: viewers > 0

    property real cpu: 0                 // 0..1
    property var cpuHistory: []          // last 40 samples, 0..1
    property real memUsed: 0             // bytes
    property real memTotal: 0
    property real temp: -1               // °C, -1 = unknown
    property int fan: -1                 // rpm, -1 = no fan sensor
    property real uptime: 0              // seconds
    property real diskUsed: 0
    property real diskTotal: 0

    property var _prevCpu: null
    property string tempPath: ""
    property string fanPath: ""

    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: root.active
        onTriggered: {
            stat.reload(); meminfo.reload(); up.reload();
            if (root.tempPath) tempFile.reload();
            if (root.fanPath) fanFile.reload();
        }
    }
    // disk usage changes slowly: check when someone starts watching
    onActiveChanged: if (active) df.running = true

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + (f[4] || 0), total = f.reduce((a, b) => a + b, 0);
            if (root._prevCpu) {
                const dt = total - root._prevCpu.total, di = idle - root._prevCpu.idle;
                root.cpu = dt > 0 ? Math.max(0, Math.min(1, 1 - di / dt)) : 0;
                const h = root.cpuHistory.concat([root.cpu]);
                root.cpuHistory = h.length > 40 ? h.slice(h.length - 40) : h;
            }
            root._prevCpu = { total: total, idle: idle };
        }
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const v = {};
            text().split("\n").forEach(l => { const m = l.match(/^(\w+):\s+(\d+)/); if (m) v[m[1]] = +m[2] * 1024; });
            root.memTotal = v.MemTotal || 0;
            root.memUsed = (v.MemTotal || 0) - (v.MemAvailable || 0);
        }
    }
    FileView { id: up; path: "/proc/uptime"; onLoaded: root.uptime = parseFloat(text()) || 0 }
    FileView { id: tempFile; path: root.tempPath; printErrors: false; onLoaded: root.temp = (parseInt(text()) || 0) / 1000 }
    FileView { id: fanFile; path: root.fanPath; printErrors: false; onLoaded: { const r = parseInt(text()); root.fan = isNaN(r) ? -1 : r; } }

    // find the CPU temperature (coretemp / k10temp) and a fan sensor once at start
    Process {
        running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do n=$(cat $h/name 2>/dev/null); "
            + "case $n in coretemp|k10temp|zenpower|cpu_thermal) [ -r $h/temp1_input ] && echo temp $h/temp1_input;; esac; "
            + "[ -r $h/fan1_input ] && echo fan $h/fan1_input; done"]
        stdout: StdioCollector {
            onStreamFinished: text.split("\n").forEach(l => {
                const [k, p] = l.split(" ");
                if (k === "temp" && !root.tempPath) root.tempPath = p;
                if (k === "fan" && !root.fanPath) root.fanPath = p;
            })
        }
    }
    Process {
        id: df
        command: ["df", "-B1", "--output=used,size", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")[1];
                if (!l) return;
                const [u, s] = l.trim().split(/\s+/).map(Number);
                root.diskUsed = u; root.diskTotal = s;
            }
        }
    }

    function gib(b) { return (b / 1073741824).toFixed(1); }
    function duration(sec) {
        const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60);
        return (d ? d + "d " : "") + (d || h ? h + "h " : "") + m + "m";
    }
}
