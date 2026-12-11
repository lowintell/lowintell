import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.components

WlSessionLockSurface {
    id: surface
    color: Theme.bgDeep

    // background: the current wallpaper, blurred
    Image {
        id: wall
        anchors.fill: parent
        source: Settings.wallpaper.current ? "file://" + Settings.wallpaper.current : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: surface.width / 2
        sourceSize.height: surface.height / 2
        asynchronous: true
        visible: !Settings.lock.blur
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        visible: Settings.lock.blur
        blurEnabled: true
        blur: 1.0
        blurMax: 48
        brightness: -0.08
    }
    Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.bgDeep, 0.45) }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    ColumnLayout {
        id: center
        anchors.centerIn: parent
        width: 440
        spacing: 18
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 300 } }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, Settings.general.use24h ? "HH:mm" : "h:mm")
            font.pixelSize: 96
            font.bold: true
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            font.pixelSize: Theme.fontSize + 5
            color: Theme.textDim
        }

        // now playing (same data as the media panel)
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 16
            visible: Settings.lock.showMedia && MediaService.active
            implicitHeight: media.implicitHeight + 28
            radius: Theme.radius
            color: Theme.alpha(Theme.bg, 0.7)
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.7)
            MediaCard {
                id: media
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 14
                artSize: 84
            }
        }

        // password
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 12
            implicitHeight: 52
            radius: height / 2
            color: Theme.alpha(Theme.bg, 0.8)
            border.width: 1
            border.color: LockService.message ? Theme.urgent : input.activeFocus ? Theme.accent : Theme.border

            Row {
                anchors.centerIn: parent
                spacing: 8
                visible: input.text.length > 0
                Repeater {
                    model: Math.min(input.text.length, 24)
                    Rectangle { width: 10; height: 10; radius: 5; color: Theme.text }
                }
            }
            Label {
                anchors.centerIn: parent
                visible: input.text.length === 0
                text: LockService.busy ? "Checking…" : "Password"
                color: Theme.muted
            }
            TextInput {
                id: input
                anchors.fill: parent
                opacity: 0
                focus: true
                echoMode: TextInput.Password
                enabled: !LockService.busy
                onAccepted: { LockService.tryUnlock(text); text = ""; }
                Keys.onEscapePressed: text = ""
                Component.onCompleted: forceActiveFocus()
            }
            MouseArea { anchors.fill: parent; onClicked: input.forceActiveFocus() }
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: LockService.message
            visible: text !== ""
            color: Theme.urgent
        }
    }

    // shut down / restart, bottom left. First press arms it, a second press within 4 s does it,
    // so a stray click or key can't turn the laptop off.
    Row {
        id: powerRow
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 20
        spacing: 10
        property string armed: ""     // "poweroff" | "reboot" | ""

        Timer { id: disarm; interval: 4000; onTriggered: powerRow.armed = "" }

        function press(action) {
            if (armed === action) {
                armed = "";
                // same as the wlogout menu; loginctl works without root, plain command as fallback
                Quickshell.execDetached(["sh", "-c", "loginctl " + action + " || " + action]);
                return;
            }
            armed = action;
            disarm.restart();
        }

        Repeater {
            model: [
                { action: "poweroff", icon: "power_settings_new", label: "Shut down" },
                { action: "reboot", icon: "restart_alt", label: "Restart" }
            ]
            Rectangle {
                required property var modelData
                readonly property bool isArmed: powerRow.armed === modelData.action
                implicitHeight: 40
                implicitWidth: btnRow.implicitWidth + 28
                radius: height / 2
                color: isArmed ? Theme.urgent : btnArea.containsMouse ? Theme.alpha(Theme.text, 0.16) : Theme.alpha(Theme.bg, 0.55)
                border.width: 1
                border.color: Theme.alpha(Theme.border, 0.8)
                Behavior on color { ColorAnimation { duration: Theme.anim } }
                Row {
                    id: btnRow
                    anchors.centerIn: parent
                    spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; icon: modelData.icon; size: 20; color: isArmed ? Theme.bg : Theme.text }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: isArmed ? "Press again to " + modelData.label.toLowerCase() : modelData.label
                        color: isArmed ? Theme.bg : Theme.text
                    }
                }
                MouseArea {
                    id: btnArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: powerRow.press(modelData.action)
                }
            }
        }
    }

    // battery, bottom right
    Label {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        visible: PowerService.hasBattery
        text: Math.round(PowerService.percent) + "%" + (PowerService.charging ? " ⚡" : "")
        color: Theme.textDim
    }
}
