import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.components

// About Tide: an animated banner (rolling waves, a floating logo) plus versions and handy links.
// The waves are drawn once and only slid sideways (cheap); everything stops when this page
// isn't shown, and stays still when animations are turned off in General.
ColumnLayout {
    id: page
    spacing: 14
    readonly property bool moving: visible && Settings.general.animations

    // ---------- banner ----------
    Rectangle {
        id: banner
        Layout.fillWidth: true
        implicitHeight: 250
        radius: Theme.radius
        color: Theme.card
        clip: true

        // soft glow behind the logo
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            width: 170; height: 170; radius: 85
            color: Theme.alpha(Theme.accent, 0.10)
        }

        // three layers of waves, back to front: slower and fainter at the back
        Repeater {
            model: [
                { color: Theme.tertiary, opacity: 0.16, amp: 9,  period: 260, speed: 9000, y: 192, dir: 1 },
                { color: Theme.secondary, opacity: 0.24, amp: 11, period: 210, speed: 6500, y: 206, dir: -1 },
                { color: Theme.accent,    opacity: 0.40, amp: 8,  period: 170, speed: 4200, y: 222, dir: 1 }
            ]
            Item {
                id: layer
                required property var modelData
                readonly property real p: modelData.period
                width: banner.width
                height: banner.height
                opacity: modelData.opacity

                Shape {
                    id: wave
                    // wide enough to slide one full period and still cover the banner
                    width: banner.width + layer.p * 2
                    height: banner.height
                    x: layer.modelData.dir > 0 ? -layer.p : 0
                    // drawn once into a texture; the animation only moves that picture
                    layer.enabled: true
                    layer.smooth: true
                    ShapePath {
                        strokeWidth: -1
                        fillColor: layer.modelData.color
                        PathSvg { path: page.wavePath(wave.width, banner.height, layer.modelData.y, layer.modelData.amp, layer.p) }
                    }
                    NumberAnimation on x {
                        running: page.moving
                        loops: Animation.Infinite
                        from: layer.modelData.dir > 0 ? -layer.p : 0
                        to: layer.modelData.dir > 0 ? 0 : -layer.p
                        duration: layer.modelData.speed
                    }
                }
            }
        }

        // logo + name
        Column {
            id: logo
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22 + bob
            spacing: 2
            property real bob: 0
            SequentialAnimation on bob {
                running: page.moving
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: -7; duration: 1900; easing.type: Easing.InOutSine }
                NumberAnimation { from: -7; to: 0; duration: 1900; easing.type: Easing.InOutSine }
            }
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                icon: "waves"
                size: 64
                color: Theme.accent
                rotation: logo.bob * 0.6     // a slight rock with the bob
            }
            Label {
                id: name
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Tide"
                font.pixelSize: 38
                font.bold: true
                font.letterSpacing: 2
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "a Quickshell shell for Hyprland"
                color: Theme.textDim
                font.pixelSize: Theme.fontSize - 1
            }
        }

        // entrance: fade and rise in each time the page opens
        opacity: 0
        transform: Translate { id: rise; y: 10 }
        onVisibleChanged: if (visible) intro.restart()
        Component.onCompleted: intro.restart()
        ParallelAnimation {
            id: intro
            NumberAnimation { target: banner; property: "opacity"; from: 0; to: 1; duration: Theme.anim * 2.5; easing.type: Easing.OutCubic }
            NumberAnimation { target: rise; property: "y"; from: 10; to: 0; duration: Theme.anim * 2.5; easing.type: Easing.OutCubic }
            NumberAnimation { target: name; property: "font.letterSpacing"; from: 10; to: 2; duration: Theme.anim * 4; easing.type: Easing.OutCubic }
        }
    }

    // ---------- details ----------
    Section {
        title: "Versions"
        SettingRow { label: "Tide"; hint: "Built " + page.builtOn }
        SettingRow { label: "Quickshell"; hint: page.qsVersion || "…" }
        SettingRow { label: "Hyprland"; hint: page.hyprVersion || "…" }
        SettingRow { label: "Colours"; hint: Settings.theme.mode === "wallpaper" ? "From the wallpaper (" + Settings.theme.scheme.replace("scheme-", "") + ")" : "Preset: " + Settings.theme.preset }
    }

    Section {
        title: "Files"
        SettingRow { label: "Shell"; hint: Quickshell.shellDir.replace(Paths.home, "~")
            IconButton { icon: "folder_open"; onClicked: Quickshell.execDetached(["xdg-open", Quickshell.shellDir]) } }
        SettingRow { label: "Settings"; hint: "~/.config/quickshell/settings.json" }
        SettingRow { label: "Saved colour presets"; hint: Paths.presets.replace(Paths.home, "~")
            IconButton { icon: "folder_open"; onClicked: Quickshell.execDetached(["xdg-open", Paths.presets]) } }
        SettingRow { label: "Reload the shell"; hint: "Re-reads every file; settings are kept"
            IconButton { icon: "refresh"; onClicked: Quickshell.reload(true) } }
    }

    Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        color: Theme.textDim
        font.pixelSize: Theme.fontSize - 2
        text: "Made with Claude Code · December 2026"
    }

    // ---------- helpers ----------
    // a sine wave filled down to the bottom, built from smooth cubic segments
    function wavePath(w, h, base, amp, period) {
        const k = 0.3642 * period / 2;     // control offset that makes cubic halves look like a sine
        let d = "M 0 " + h + " L 0 " + base;
        for (let x = 0, up = true; x < w + period; x += period / 2, up = !up) {
            const y2 = base, cy = up ? base - amp * 1.27 : base + amp * 1.27;
            d += " C " + (x + k) + " " + cy + " " + (x + period / 2 - k) + " " + cy + " " + (x + period / 2) + " " + y2;
        }
        return d + " L " + (w + period) + " " + h + " Z";
    }

    property string qsVersion: ""
    property string hyprVersion: ""
    readonly property string builtOn: "9 December 2026"
    Process {
        running: true
        command: ["sh", "-c", "qs --version 2>/dev/null | head -1 | cut -d' ' -f2; hyprctl version -j 2>/dev/null | sed -n 's/.*\"tag\": *\"\\([^\"]*\\)\".*/\\1/p' | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                page.qsVersion = l[0] || "unknown";
                page.hyprVersion = l[1] || "unknown";
            }
        }
    }
}
