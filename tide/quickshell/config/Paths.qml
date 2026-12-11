pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/tide-shell"
    readonly property string runtime: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/tide-shell"
    readonly property string scripts: Quickshell.shellDir + "/scripts"
    readonly property string presets: Quickshell.shellDir + "/savedpresetcolors"

    // Make sure our own folders exist before anything writes into them.
    Process {
        running: true
        command: ["mkdir", "-p", root.cache + "/thumbs", root.runtime, root.presets]
    }
}
