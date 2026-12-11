import QtQuick
import Quickshell
import qs.config
import qs.components

// Updates once a minute. Click: notification center.
Pill {
    SystemClock { id: clock; precision: SystemClock.Minutes }
    onClicked: UiState.toggle("notifications")
    highlighted: UiState.panel === "notifications"
    Row {
        height: parent.height
        spacing: 8
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, Settings.general.use24h ? "HH:mm" : "h:mm AP")
            font.bold: true
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, "ddd d MMM")
            color: Theme.textDim
        }
    }
}
