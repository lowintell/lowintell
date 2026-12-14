import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.components

// Dashboard (SUPER+D): slides in from the edge chosen in Settings → Dashboard.
// The window never resizes and is exactly the panel's size; only the box inside slides.
// Its contents are only loaded while it's open, so nothing runs (stats, weather, media timers) while it's closed.
PanelWindow {
    id: win
    readonly property bool open: UiState.panel === "dashboard"
    readonly property string edge: Settings.dashboard.edge
    readonly property bool side: edge === "left" || edge === "right"
    readonly property int size: Math.max(300, Settings.dashboard.size)

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: open || box.opacity > 0
    color: "transparent"
    WlrLayershell.namespace: "tide-dashboard"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0

    anchors.left: edge !== "right"
    anchors.right: edge !== "left"
    anchors.top: edge !== "bottom"
    anchors.bottom: edge !== "top"
    margins.left: 8; margins.right: 8; margins.top: 8; margins.bottom: 8
    implicitWidth: side ? size : 0
    implicitHeight: side ? 0 : size
    // no input mask: the window is exactly the size of the panel. (A mask taken from `box`
    // was measured mid-slide and stayed shifted, so clicks near one edge fell "outside".)

    HyprlandFocusGrab {
        active: win.open && !UiState.screenshotMode
        windows: [win].concat(UiState.barWindows)
        onCleared: if (win.open) UiState.close()
    }

    Rectangle {
        id: box
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.panel
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.8)
        opacity: win.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim * 1.4 } }
        // slide in from the chosen edge
        readonly property real away: win.side ? win.size * 0.35 : win.size * 0.35
        transform: Translate {
            x: win.open ? 0 : win.edge === "left" ? -box.away : win.edge === "right" ? box.away : 0
            y: win.open ? 0 : win.edge === "top" ? -box.away : win.edge === "bottom" ? box.away : 0
            Behavior on x { NumberAnimation { duration: Theme.anim * 1.6; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: Theme.anim * 1.6; easing.type: Easing.OutCubic } }
        }

        Loader {
            anchors.fill: parent
            anchors.margins: 14
            active: win.open || box.opacity > 0
            sourceComponent: content
        }
    }

    Component {
        id: content
        Flickable {
            id: flick
            contentHeight: grid.implicitHeight + (addBack.visible ? addBack.height + 12 : 0)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            focus: true
            Keys.onEscapePressed: UiState.close()
            Component.onCompleted: { SystemStats.viewers++; WeatherService.wanted(); forceActiveFocus(); }
            Component.onDestruction: SystemStats.viewers--

            // ---- drag and drop ----
            // Grab a card by its handle; the card follows the pointer, the card it would
            // swap places with is outlined, and the order is saved when you let go.
            property int dragFrom: -1           // index (among shown cards) being dragged
            property int dropAt: -1             // index it would land on
            property real scrollShift: 0        // how far the view auto-scrolled mid-drag
            readonly property var shown: Settings.dashboard.cards.filter(c => c.on)

            function updateDrop(slot) {
                const cx = slot.x + slot.width / 2 + slot.dx, cy = slot.y + slot.height / 2 + slot.dy;
                let best = -1, bd = Infinity;
                for (let i = 0; i < cards.count; i++) {
                    const it = cards.itemAt(i);
                    if (!it) continue;
                    const d = Math.hypot(it.x + it.width / 2 - cx, it.y + it.height / 2 - cy);
                    if (d < bd) { bd = d; best = i; }
                }
                dropAt = best;
            }
            // scroll the list while a card is held near the top or bottom
            Timer {
                interval: 16; repeat: true
                running: flick.dragFrom >= 0
                onTriggered: {
                    const slot = cards.itemAt(flick.dragFrom);
                    if (!slot) return;
                    const y = slot.y + slot.dy + 40 - flick.contentY;
                    const max = Math.max(0, flick.contentHeight - flick.height);
                    let step = y < 30 ? -8 : y > flick.height - 30 ? 8 : 0;
                    step = Math.max(-flick.contentY, Math.min(max - flick.contentY, step));
                    if (step !== 0) { flick.contentY += step; flick.scrollShift += step; flick.updateDrop(slot); }
                }
            }

            // Masonry: cards go into columns left to right (in their saved order) and each
            // column stacks its own cards, so a tall card never leaves a gap beside it.
            Item {
                id: grid
                width: flick.width
                // side panels stack cards; top/bottom panels lay them out in columns
                readonly property int columns: win.side ? 1 : Math.max(1, Math.min(flick.shown.length, Math.floor((flick.width + gap) / 330)))
                readonly property real gap: 12
                readonly property real colW: (width - (columns - 1) * gap) / columns
                property var heights: []
                function setH(i, h) { const a = heights.slice(); a[i] = h; heights = a; }
                function yFor(i, hs) {
                    let y = 0;
                    for (let j = i - columns; j >= 0; j -= columns) y += (hs[j] || 0) + gap;
                    return y;
                }
                implicitHeight: {
                    let m = 0;
                    for (let c = 0; c < columns; c++) {
                        let h = 0, n = 0;
                        for (let j = c; j < flick.shown.length; j += columns) { h += heights[j] || 0; n++; }
                        m = Math.max(m, h + Math.max(0, n - 1) * gap);
                    }
                    return m;
                }
                height: implicitHeight
                Repeater {
                    id: cards
                    model: flick.shown
                    Item {
                        id: slot
                        required property var modelData
                        required property int index
                        readonly property bool dragging: flick.dragFrom === index
                        property real dx: 0
                        property real dy: 0
                        width: grid.colW
                        x: (index % grid.columns) * (grid.colW + grid.gap)
                        y: grid.yFor(index, grid.heights)
                        height: implicitHeight
                        onImplicitHeightChanged: grid.setH(index, implicitHeight)
                        Component.onCompleted: grid.setH(index, implicitHeight)
                        implicitHeight: card.implicitHeight
                        z: dragging ? 10 : 0

                        Loader {
                            id: card
                            width: parent.width
                            sourceComponent: ({ clock: clockCard, calendar: calendarCard, weather: weatherCard,
                                system: systemCard, media: mediaCard, notifications: notifCard, build: buildCard })[slot.modelData.id] || null
                            opacity: slot.dragging ? 0.9 : 1
                            scale: slot.dragging ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.anim } }
                            transform: Translate { x: slot.dx; y: slot.dy }
                        }
                        // where the dragged card will land
                        Rectangle {
                            anchors.fill: card
                            radius: Theme.radius - 4
                            color: Theme.alpha(Theme.accent, 0.08)
                            border.width: 2
                            border.color: Theme.accent
                            visible: flick.dragFrom >= 0 && flick.dropAt === slot.index && !slot.dragging
                        }
                        HoverHandler { id: hover }
                        // hide this card (bring it back from the "Add back" row below, or Settings)
                        Rectangle {
                            anchors.top: card.top
                            anchors.right: grip.left
                            anchors.topMargin: 8
                            anchors.rightMargin: 2
                            width: 28; height: 28; radius: 8
                            visible: flick.dragFrom < 0
                            color: closeHover.hovered ? Theme.alpha(Theme.urgent, 0.18) : "transparent"
                            opacity: hover.hovered ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                            Icon { anchors.centerIn: parent; icon: "close"; size: 18; color: closeHover.hovered ? Theme.urgent : Theme.textDim }
                            HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: Settings.setCard(slot.modelData.id, false) }
                        }
                        // the grip, top-right corner, shown on hover
                        Rectangle {
                            id: grip
                            anchors.top: card.top
                            anchors.right: card.right
                            anchors.margins: 8
                            width: 28; height: 28; radius: 8
                            transform: Translate { x: slot.dx; y: slot.dy }
                            color: gripHover.hovered || slot.dragging ? Theme.alpha(Theme.text, 0.12) : "transparent"
                            opacity: hover.hovered || slot.dragging ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                            Icon { anchors.centerIn: parent; icon: "drag_indicator"; size: 18; color: Theme.textDim }
                            HoverHandler { id: gripHover; cursorShape: slot.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
                            DragHandler {
                                target: null
                                onActiveChanged: {
                                    if (active) {
                                        flick.interactive = false;
                                        flick.scrollShift = 0;
                                        flick.dragFrom = slot.index;
                                        flick.dropAt = slot.index;
                                    } else {
                                        const from = flick.dragFrom, to = flick.dropAt;
                                        flick.dragFrom = -1; flick.dropAt = -1;
                                        slot.dx = 0; slot.dy = 0;
                                        flick.interactive = true;
                                        if (to >= 0 && to !== from)
                                            Settings.moveCardTo(flick.shown[from].id, flick.shown[to].id);
                                    }
                                }
                                onTranslationChanged: if (active) {
                                    slot.dx = translation.x;
                                    slot.dy = translation.y + flick.scrollShift;
                                    flick.updateDrop(slot);
                                }
                            }
                        }
                    }
                }
            }

            // hidden cards can be brought back right here
            Flow {
                id: addBack
                readonly property var hidden: Settings.dashboard.cards.filter(c => !c.on)
                visible: hidden.length > 0
                anchors.top: grid.bottom
                anchors.topMargin: 12
                width: flick.width
                spacing: 6
                Label { text: "Add back:"; color: Theme.textDim; height: 30; verticalAlignment: Text.AlignVCenter; rightPadding: 4 }
                Repeater {
                    model: addBack.hidden
                    Rectangle {
                        required property var modelData
                        readonly property string name: ({ clock: "Clock", calendar: "Calendar", weather: "Weather",
                            system: "System", media: "Now playing", notifications: "Notifications", build: "Portage" })[modelData.id] || modelData.id
                        height: 30
                        width: chip.implicitWidth + 20
                        radius: 15
                        color: chipHover.hovered ? Theme.accentSoft : Theme.card
                        border.width: 1
                        border.color: Theme.alpha(Theme.border, 0.6)
                        Row {
                            id: chip
                            anchors.centerIn: parent
                            spacing: 4
                            Icon { anchors.verticalCenter: parent.verticalCenter; icon: "add"; size: 16; color: chipHover.hovered ? Theme.accentSoftText : Theme.accent }
                            Label { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.name; color: chipHover.hovered ? Theme.accentSoftText : Theme.text }
                        }
                        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Settings.setCard(parent.modelData.id, true) }
                    }
                }
            }
        }
    }

    // ---------- cards ----------
    component DCard: Card {
        id: dc
        default property alias body: col.data
        property string title: ""
        implicitHeight: col.implicitHeight + 28
        ColumnLayout {
            id: col
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.margins: 14
            spacing: 8
            Label { visible: dc.title !== ""; text: dc.title; color: Theme.accent; font.bold: true; font.pixelSize: Theme.fontSize - 1 }
        }
    }

    // a labelled bar, e.g. memory or disk
    component Meter: ColumnLayout {
        property string label
        property string value
        property real fraction: 0
        property color barColor: Theme.accent
        Layout.fillWidth: true
        spacing: 3
        RowLayout {
            Layout.fillWidth: true
            Label { text: parent.parent.label; color: Theme.textDim; Layout.fillWidth: true }
            Label { text: parent.parent.value }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6; radius: 3
            color: Theme.overlay
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, parent.parent.fraction))
                height: parent.height; radius: 3
                color: parent.parent.barColor
                Behavior on width { NumberAnimation { duration: Theme.anim * 2 } }
            }
        }
    }

    Component {
        id: clockCard
        DCard {
            SystemClock { id: clk; precision: SystemClock.Minutes }
            readonly property int hour: clk.date.getHours()
            Label {
                text: Qt.formatDateTime(clk.date, Settings.general.use24h ? "HH:mm" : "h:mm AP")
                font.pixelSize: 54; font.bold: true
            }
            Label { text: Qt.formatDateTime(clk.date, "dddd, d MMMM yyyy"); color: Theme.textDim; font.pixelSize: Theme.fontSize + 1 }
            Label {
                Layout.topMargin: 4
                text: (hour < 5 ? "Good night" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening")
                    + ", " + Paths.home.split("/").pop()
                color: Theme.accent
            }
        }
    }

    Component {
        id: calendarCard
        DCard {
            id: cal
            title: "Calendar"
            SystemClock { id: today; precision: SystemClock.Hours }
            property int offset: 0      // months away from this one
            readonly property date month: new Date(today.date.getFullYear(), today.date.getMonth() + offset, 1)
            // Monday-first grid of 42 days covering the month
            readonly property var days: {
                const first = new Date(month), lead = (first.getDay() + 6) % 7, out = [];
                for (let i = 0; i < 42; i++) out.push(new Date(first.getFullYear(), first.getMonth(), 1 - lead + i));
                return out;
            }
            RowLayout {
                Layout.fillWidth: true
                Label { text: Qt.formatDate(cal.month, "MMMM yyyy"); font.bold: true; Layout.fillWidth: true }
                IconButton { icon: "today"; visible: cal.offset !== 0; implicitWidth: 28; implicitHeight: 28; onClicked: cal.offset = 0 }
                IconButton { icon: "chevron_left"; implicitWidth: 28; implicitHeight: 28; onClicked: cal.offset-- }
                IconButton { icon: "chevron_right"; implicitWidth: 28; implicitHeight: 28; onClicked: cal.offset++ }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: 2; columnSpacing: 2
                Repeater {
                    model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                    Label { required property var modelData; text: modelData; color: Theme.muted; font.pixelSize: Theme.fontSize - 2; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                }
                Repeater {
                    model: cal.days
                    Rectangle {
                        required property var modelData
                        readonly property bool isToday: modelData.toDateString() === today.date.toDateString()
                        readonly property bool inMonth: modelData.getMonth() === cal.month.getMonth()
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 14
                        color: isToday ? Theme.accent : "transparent"
                        Label {
                            anchors.centerIn: parent
                            text: parent.modelData.getDate()
                            color: parent.isToday ? Theme.accentText : parent.inMonth ? Theme.text : Theme.muted
                            font.bold: parent.isToday
                            font.pixelSize: Theme.fontSize - 1
                        }
                    }
                }
            }
        }
    }

    Component {
        id: weatherCard
        DCard {
            title: "Weather"
            readonly property var w: WeatherService.data
            // no city yet
            ColumnLayout {
                visible: WeatherService.city === ""
                Layout.fillWidth: true
                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; text: "Add your city in Settings → Dashboard to see the weather." }
                IconButton { icon: "settings"; onClicked: UiState.openSettings("dashboard") }
            }
            Label {
                visible: WeatherService.city !== "" && !w
                text: WeatherService.error || "Loading…"
                color: WeatherService.error ? Theme.urgent : Theme.textDim
            }
            RowLayout {
                visible: !!w
                Layout.fillWidth: true
                spacing: 14
                Icon { icon: w ? WeatherService.icon(w.current.code, w.current.day) : ""; size: 52; color: Theme.accent }
                ColumnLayout {
                    spacing: 0
                    Label { text: w ? w.current.temp + WeatherService.unit : ""; font.pixelSize: 30; font.bold: true }
                    Label { text: w ? WeatherService.words(w.current.code) : ""; color: Theme.textDim }
                }
                Item { Layout.fillWidth: true }
                ColumnLayout {
                    spacing: 1
                    Label { Layout.alignment: Qt.AlignRight; text: w ? w.place : ""; font.bold: true }
                    Label { Layout.alignment: Qt.AlignRight; text: w ? "Feels " + w.current.feels + "°" : ""; color: Theme.textDim; font.pixelSize: Theme.fontSize - 2 }
                    Label { Layout.alignment: Qt.AlignRight; text: w ? w.current.humidity + "% · " + w.current.wind + " km/h" : ""; color: Theme.textDim; font.pixelSize: Theme.fontSize - 2 }
                }
            }
            RowLayout {
                visible: !!w
                Layout.fillWidth: true
                Repeater {
                    model: w ? w.days.slice(1, 4) : []
                    ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 2
                        Label { Layout.alignment: Qt.AlignHCenter; text: Qt.formatDate(new Date(modelData.date + "T12:00"), "ddd"); color: Theme.textDim }
                        Icon { Layout.alignment: Qt.AlignHCenter; icon: WeatherService.icon(modelData.code, true); size: 22 }
                        Label { Layout.alignment: Qt.AlignHCenter; text: modelData.hi + "° / " + modelData.lo + "°"; font.pixelSize: Theme.fontSize - 1 }
                    }
                }
            }
        }
    }

    Component {
        id: systemCard
        DCard {
            title: "System"
            // CPU: number + a small history graph (bars, no canvas)
            RowLayout {
                Layout.fillWidth: true
                Label { text: "CPU"; color: Theme.textDim; Layout.fillWidth: true }
                Label { text: Math.round(SystemStats.cpu * 100) + "%" }
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: 42
                Row {
                    anchors.fill: parent
                    spacing: 2
                    Repeater {
                        model: 40
                        Item {
                            required property int index
                            readonly property var hist: SystemStats.cpuHistory
                            readonly property real v: hist[index - (40 - hist.length)] ?? 0
                            width: (parent.width - 39 * 2) / 40
                            height: parent.height
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(2, parent.height * parent.v)
                                radius: 1.5
                                color: parent.v > 0.85 ? Theme.urgent : Theme.alpha(Theme.accent, 0.4 + parent.v * 0.6)
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                RowLayout {
                    visible: SystemStats.temp >= 0
                    spacing: 4
                    Icon { icon: "device_thermostat"; size: 18; color: SystemStats.temp >= 90 ? Theme.urgent : SystemStats.temp >= 75 ? Theme.warn : Theme.textDim }
                    Label { text: Math.round(SystemStats.temp) + "°C" }
                }
                RowLayout {
                    visible: SystemStats.fan >= 0
                    spacing: 4
                    Icon { icon: "mode_fan"; size: 18; color: Theme.textDim }
                    Label { text: SystemStats.fan + " rpm" }
                }
                RowLayout {
                    visible: PowerService.hasBattery
                    spacing: 4
                    Icon { icon: PowerService.batteryIcon; size: 18; color: Theme.textDim }
                    Label { text: Math.round(PowerService.percent) + "%" + (PowerService.charging ? " ⚡" : "") }
                }
                Item { Layout.fillWidth: true }
            }
            Meter {
                label: "Memory"
                value: SystemStats.gib(SystemStats.memUsed) + " / " + SystemStats.gib(SystemStats.memTotal) + " GiB"
                fraction: SystemStats.memTotal ? SystemStats.memUsed / SystemStats.memTotal : 0
            }
            Meter {
                label: "Disk"
                value: SystemStats.gib(SystemStats.diskUsed) + " / " + SystemStats.gib(SystemStats.diskTotal) + " GiB"
                fraction: SystemStats.diskTotal ? SystemStats.diskUsed / SystemStats.diskTotal : 0
                barColor: Theme.secondary
            }
            Label { text: "Up " + SystemStats.duration(SystemStats.uptime); color: Theme.textDim; font.pixelSize: Theme.fontSize - 2 }
        }
    }

    Component {
        id: mediaCard
        DCard {
            title: "Now playing"
            MediaCard { Layout.fillWidth: true; visible: MediaService.active }
            Label { visible: !MediaService.active; text: "Nothing playing"; color: Theme.textDim }
        }
    }

    Component {
        id: notifCard
        DCard {
            title: ""
            RowLayout {
                Layout.fillWidth: true
                Label { text: "Notifications"; color: Theme.accent; font.bold: true; font.pixelSize: Theme.fontSize - 1; Layout.fillWidth: true }
                Label { text: NotifService.count ? NotifService.count : ""; color: Theme.textDim }
                IconButton { icon: "clear_all"; visible: NotifService.count > 0; implicitWidth: 28; implicitHeight: 28; onClicked: NotifService.clearAll() }
            }
            Label { visible: NotifService.count === 0; text: "You're all caught up"; color: Theme.textDim }
            Repeater {
                model: NotifService.history.slice(0, 4)
                NotificationCard { required property var modelData; notif: modelData; Layout.fillWidth: true }
            }
            Label {
                visible: NotifService.count > 4
                text: "+" + (NotifService.count - 4) + " more in the notification centre"
                color: Theme.textDim; font.pixelSize: Theme.fontSize - 2
            }
        }
    }

    // Portage: what emerge is building right now, or how the last update went
    Component {
        id: buildCard
        DCard {
            id: bc
            title: "Portage"
            readonly property var n: BuildService.now
            readonly property var l: BuildService.last
            readonly property bool busy: BuildService.busy
            readonly property bool building: busy && n.started > 0
            // ticks once a second, only while something is building and the dashboard is open
            property real clock: Date.now() / 1000
            Timer { interval: 1000; repeat: true; running: bc.busy; onTriggered: bc.clock = Date.now() / 1000 }
            function ago(t) {
                const d = Date.now() / 1000 - t;
                if (d < 60) return "just now";
                if (d < 3600) return Math.floor(d / 60) + "m ago";
                if (d < 86400) return Math.floor(d / 3600) + "h ago";
                return Qt.formatDateTime(new Date(t * 1000), "ddd d MMM, " + (Settings.general.use24h ? "HH:mm" : "h:mm AP"));
            }
            // share of a package that's probably done, from how long it usually takes
            function part(a) { return a.avg > 0 ? Math.min(0.97, (bc.clock - a.start) / a.avg) : 0; }

            Label {
                visible: !BuildService.readable
                Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim
                text: "Can't read /var/log/emerge.log. Your user needs to be in the portage group."
            }

            // ---- syncing ----
            RowLayout {
                visible: bc.busy && bc.n.sync !== ""
                spacing: 8
                Icon {
                    id: syncIcon
                    icon: "sync"; size: 20; color: Theme.accent
                    // a separate animation (not "on rotation"), so it only runs while syncing
                    RotationAnimation {
                        target: syncIcon; property: "rotation"
                        running: bc.busy && bc.n.sync !== ""
                        from: 360; to: 0; duration: 1600; loops: Animation.Infinite
                    }
                }
                Label { text: bc.n ? "Syncing " + bc.n.sync + "…" : "" }
            }

            // ---- building ----
            RowLayout {
                visible: bc.building
                Layout.fillWidth: true
                Rectangle {
                    id: pulseDot
                    width: 8; height: 8; radius: 4; color: Theme.accent
                    SequentialAnimation {
                        running: bc.building; loops: Animation.Infinite
                        NumberAnimation { target: pulseDot; property: "opacity"; to: 0.25; duration: 700 }
                        NumberAnimation { target: pulseDot; property: "opacity"; to: 1; duration: 700 }
                    }
                }
                Label { text: "Updating"; font.bold: true; Layout.fillWidth: true }
                Label { text: bc.n ? bc.n.done + " of " + bc.n.total + " done" : ""; color: Theme.textDim }
            }
            Rectangle {
                visible: bc.building
                Layout.fillWidth: true
                implicitHeight: 6; radius: 3
                color: Theme.overlay
                Rectangle {
                    height: parent.height; radius: 3; color: Theme.accent
                    width: !bc.building ? 0 : parent.width * Math.min(1,
                        (bc.n.done + bc.n.active.reduce((s, a) => s + bc.part(a), 0)) / Math.max(1, bc.n.total))
                    Behavior on width { NumberAnimation { duration: Theme.anim * 2 } }
                }
            }
            Repeater {
                model: bc.building ? bc.n.active : []
                ColumnLayout {
                    id: pk
                    required property var modelData
                    readonly property real took: bc.clock - modelData.start
                    readonly property string cat: modelData.atom.split("/")[0]
                    readonly property string name: modelData.atom.split("/").slice(1).join("/")
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: pk.name; font.bold: true; font.pixelSize: Theme.fontSize + 2; elide: Text.ElideRight; Layout.fillWidth: true }
                        Label { text: "#" + pk.modelData.index; color: Theme.muted; font.pixelSize: Theme.fontSize - 2 }
                    }
                    Label { text: pk.cat; color: Theme.muted; font.pixelSize: Theme.fontSize - 2 }
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: pk.modelData.phase; color: Theme.accent }
                        Label { text: "· " + BuildService.duration(pk.took); color: Theme.textDim; Layout.fillWidth: true }
                        Label {
                            color: pk.modelData.avg > 0 && pk.took > pk.modelData.avg * 1.25 ? Theme.warn : Theme.textDim
                            font.pixelSize: Theme.fontSize - 1
                            text: pk.modelData.avg < 0 ? ""
                                : pk.modelData.avg === 0 ? "first build"
                                : pk.took < pk.modelData.avg ? "~" + BuildService.duration(pk.modelData.avg - pk.took) + " left"
                                : "taking longer than usual"
                        }
                    }
                    Rectangle {
                        visible: pk.modelData.avg > 0
                        Layout.fillWidth: true
                        implicitHeight: 4; radius: 2
                        color: Theme.overlay
                        Rectangle {
                            height: parent.height; radius: 2
                            color: Theme.secondary
                            width: parent.width * bc.part(pk.modelData)
                            Behavior on width { NumberAnimation { duration: Theme.anim * 2 } }
                        }
                    }
                    Label {
                        visible: pk.modelData.avg > 0
                        text: "usually takes " + BuildService.duration(pk.modelData.avg)
                        color: Theme.muted; font.pixelSize: Theme.fontSize - 2
                    }
                }
            }
            Label {
                visible: bc.building && bc.n.command !== ""
                Layout.fillWidth: true
                text: bc.n ? "emerge " + bc.n.command : ""
                elide: Text.ElideRight
                color: Theme.muted; font.pixelSize: Theme.fontSize - 2
            }

            // ---- not running: how the last update went ----
            RowLayout {
                visible: !bc.busy && BuildService.readable
                Layout.fillWidth: true
                spacing: 10
                readonly property int code: bc.l ? bc.l.code : -2
                Icon {
                    size: 26
                    icon: parent.code === 0 ? "check_circle" : parent.code === 130 ? "pause_circle" : parent.code === -2 ? "inventory_2" : "error"
                    color: parent.code === 0 ? Theme.accent : parent.code === 130 || parent.code === -2 ? Theme.textDim : Theme.urgent
                }
                ColumnLayout {
                    spacing: 1
                    Layout.fillWidth: true
                    Label {
                        font.bold: true
                        text: !bc.l ? "No builds in the log yet"
                            : bc.l.code === 0 ? "Last update finished"
                            : bc.l.code === 130 ? "Last update was stopped"
                            : bc.l.code === -1 ? "Last update ended unexpectedly"
                            : "Last update failed"
                    }
                    Label {
                        visible: !!bc.l
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        color: Theme.textDim; font.pixelSize: Theme.fontSize - 1
                        text: !bc.l ? ""
                            : (bc.l.code === 0 ? bc.l.done + (bc.l.done === 1 ? " package" : " packages") : bc.l.done + " of " + bc.l.total + " packages")
                              + " · took " + BuildService.duration(bc.l.end - bc.l.start) + " · " + bc.ago(bc.l.end)
                    }
                }
            }
            // a failed package: where its log is
            ColumnLayout {
                visible: !bc.busy && !!bc.l && bc.l.failed !== "" && bc.l.code !== 130
                Layout.fillWidth: true
                spacing: 2
                Label { text: bc.l ? bc.l.failed : ""; color: Theme.urgent; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true; elide: Text.ElideMiddle
                        text: bc.l && bc.l.failed ? BuildService.buildLog(bc.l.failed) : ""
                        color: Theme.textDim; font.pixelSize: Theme.fontSize - 2
                    }
                    IconButton {
                        id: copyLog
                        property bool copied: false
                        icon: copied ? "check" : "content_copy"; implicitWidth: 28; implicitHeight: 28
                        onClicked: { Quickshell.execDetached(["wl-copy", BuildService.buildLog(bc.l.failed)]); copied = true; copiedReset.restart(); }
                        Timer { id: copiedReset; interval: 1500; onTriggered: copyLog.copied = false }
                    }
                }
            }
            Label {
                visible: !bc.busy && BuildService.lastSync > 0
                text: "Repositories synced " + bc.ago(BuildService.lastSync)
                color: Theme.textDim; font.pixelSize: Theme.fontSize - 2
            }

            // ---- recently built ----
            readonly property var recent: (bc.busy ? (bc.n ? bc.n.recent : []) : (bc.l ? bc.l.recent : [])).slice(0, 4)
            Label { visible: bc.recent.length > 0; Layout.topMargin: 4; text: "Recently built"; color: Theme.muted; font.pixelSize: Theme.fontSize - 2 }
            Repeater {
                model: bc.recent
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Label { text: modelData.atom.split("/").pop(); elide: Text.ElideRight; Layout.fillWidth: true; font.pixelSize: Theme.fontSize - 1 }
                    Label { text: BuildService.duration(modelData.secs); color: Theme.textDim; font.pixelSize: Theme.fontSize - 1 }
                }
            }
        }
    }
}
