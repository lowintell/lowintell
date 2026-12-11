pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.config

// The shell is the notification daemon (org.freedesktop.Notifications).
// history = every notification still tracked; popups = the ones currently on screen.
Singleton {
    id: root

    readonly property bool enabled: Settings.modules.notifications
    readonly property var history: loader.item ? loader.item.trackedNotifications.values.slice().reverse() : []
    readonly property int count: history.length
    property var popups: []
    property var times: ({})
    readonly property bool dnd: Settings.notifications.dnd

    function toggleDnd() { Settings.notifications.dnd = !Settings.notifications.dnd; }

    function onNew(n) {
        n.tracked = true;
        times[n.id] = Date.now();
        n.closed.connect(() => root.dropPopup(n));
        if (!dnd || n.urgency === NotificationUrgency.Critical) {
            const list = popups.concat([n]);
            popups = list.slice(Math.max(0, list.length - Settings.notifications.maxPopups));
        }
        const h = loader.item.trackedNotifications.values;
        const over = h.length - Settings.notifications.historyLimit;
        for (let i = 0; i < over; i++) h[i].dismiss();
    }
    function dropPopup(n) { popups = popups.filter(x => x !== n); }
    function dismiss(n) { dropPopup(n); n.dismiss(); }
    function clearAll() {
        popups = [];
        history.slice().forEach(n => n.dismiss());
    }
    function timeFor(n) {
        const t = times[n.id];
        if (!t) return "";
        const m = Math.floor((Date.now() - t) / 60000);
        if (m < 1) return "now";
        if (m < 60) return m + "m";
        return Math.floor(m / 60) + "h";
    }

    // Only owns the D-Bus name while the module is enabled.
    LazyLoader {
        id: loader
        active: root.enabled
        NotificationServer {
            keepOnReload: true
            actionsSupported: true
            bodySupported: true
            bodyMarkupSupported: true
            bodyHyperlinksSupported: true
            imageSupported: true
            persistenceSupported: true
            onNotification: n => root.onNew(n)
        }
    }

    IpcHandler {
        target: "notifications"
        function toggleDnd(): void { root.toggleDnd(); }
        function clear(): void { root.clearAll(); }
    }
}
