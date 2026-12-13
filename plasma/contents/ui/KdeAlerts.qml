import QtQuick
import QtMultimedia
import org.kde.notificationmanager as Notifications
import org.kde.kcmutils as Kcm
import org.kde.plasma.workspace.dbus as DBus
import "AlertSources.js" as Sources
import "Design.js" as Design

Item {
    id: alerts
    visible: false
    required property var configuration
    property bool primary: true
    readonly property bool available: Notifications.Server.valid
    readonly property var allowed: Sources.normalize(Design.decode(configuration.alertSources, []))
    readonly property bool soundEnabled: configuration.alertSound !== false
    readonly property var knownApplications: systemSettings.knownApplications
    property var seenSources: ({})
    property var entries: []
    property var observed: new Set()
    property var accepted: new Set()
    property double lastSound: 0
    property bool initialized: false
    property bool locked: true

    Notifications.Settings { id: systemSettings }

    Notifications.Notifications {
        id: inbox
        showExpired: true
        showDismissed: true
        showJobs: false
        groupMode: Notifications.Notifications.GroupDisabled
        blacklistedDesktopEntries: systemSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: systemSettings.historyBlacklistedServices
        urgencies: Notifications.Notifications.NormalUrgency | Notifications.Notifications.CriticalUrgency
            | (systemSettings.lowPriorityHistory ? Notifications.Notifications.LowUrgency : 0)
    }

    SoundEffect {
        id: chime
        source: Qt.resolvedUrl("../sounds/jiva-alert.wav")
        volume: 0.42
    }

    DBus.SignalWatcher {
        service: "org.freedesktop.ScreenSaver"
        path: "/ScreenSaver"
        iface: "org.freedesktop.ScreenSaver"
        function dbusActiveChanged(locked: bool) { alerts.locked = locked; }
    }

    Connections {
        target: inbox
        function onRowsInserted() { refresh.restart(); }
        function onRowsRemoved() { refresh.restart(); }
        function onDataChanged() { refresh.restart(); }
        function onModelReset() { refresh.restart(); }
    }

    Timer {
        id: refresh
        interval: 0
        onTriggered: alerts.collect()
    }

    onAllowedChanged: refresh.restart()
    onAvailableChanged: refresh.restart()
    Component.onCompleted: {
        refresh.restart();
        DBus.SessionBus.asyncCall({
            service: "org.freedesktop.ScreenSaver",
            path: "/ScreenSaver",
            iface: "org.freedesktop.ScreenSaver",
            member: "GetActive",
            signature: "()"
        }, reply => { locked = reply.value === true; }, () => {});
    }

    function sourceFor(index) {
        return Sources.source(inbox.data(index, Notifications.Notifications.DesktopEntryRole), "app")
            || Sources.source(inbox.data(index, Notifications.Notifications.NotifyRcNameRole), "service");
    }

    function collect() {
        if (!available) {
            entries = [];
            observed = new Set();
            accepted = new Set();
            initialized = false;
            return;
        }
        const names = Object.assign({}, seenSources);
        const keys = new Set();
        const permitted = new Set();
        const next = [];
        let newAlert = false;
        for (let row = 0; row < inbox.count; row++) {
            const index = inbox.index(row, 0);
            const source = sourceFor(index);
            if (!source)
                continue;
            const id = String(inbox.data(index, Notifications.Notifications.IdRole));
            const key = source + "/" + id;
            const name = Sources.text(inbox.data(index, Notifications.Notifications.ApplicationNameRole), 100);
            if (name)
                names[source] = name;
            keys.add(key);
            if (!allowed.includes(source))
                continue;
            const arriving = initialized && !observed.has(key);
            if (!arriving && !accepted.has(key))
                continue;
            permitted.add(key);
            if (arriving && permitsSound(index))
                newAlert = true;
            if (next.length < 30) {
                next.push({
                    id: id,
                    source: source,
                    name: name || source.slice(source.indexOf(":") + 1),
                    title: Sources.text(inbox.data(index, Notifications.Notifications.SummaryRole), 200),
                    message: Sources.body(inbox.data(index, Notifications.Notifications.BodyRole)),
                    time: inbox.data(index, Notifications.Notifications.CreatedRole)
                });
            }
        }
        seenSources = names;
        entries = next;
        observed = keys;
        accepted = permitted;
        if (initialized && primary && newAlert && soundEnabled && canSound())
            playSound();
        initialized = true;
    }

    function permitsSound(index) {
        const desktop = inbox.data(index, Notifications.Notifications.DesktopEntryRole);
        const service = inbox.data(index, Notifications.Notifications.NotifyRcNameRole);
        return !systemSettings.popupBlacklistedApplications.includes(desktop)
            && !systemSettings.popupBlacklistedServices.includes(service);
    }

    function canSound() {
        return !locked && !Notifications.Server.inhibited && !systemSettings.notificationsInhibitedByApplication
            && !(systemSettings.notificationsInhibitedUntil > new Date())
            && !systemSettings.notificationSoundsInhibited
            && !(systemSettings.inhibitNotificationsWhenFullscreen && systemSettings.fullscreenFocused)
            && !(systemSettings.inhibitNotificationsWhenScreensMirrored && systemSettings.screensMirrored);
    }

    function playSound() {
        if (!canSound() || Date.now() - lastSound < 850 || chime.status !== SoundEffect.Ready)
            return;
        lastSound = Date.now();
        chime.play();
    }

    function toggle(source, enabled) {
        const next = allowed.filter(value => value !== source);
        if (enabled)
            next.push(source);
        configuration.alertSources = JSON.stringify(Sources.normalize(next));
    }

    function dismiss(entry) {
        if (!allowed.includes(entry.source))
            return;
        for (let row = 0; row < inbox.count; row++) {
            const index = inbox.index(row, 0);
            if (String(inbox.data(index, Notifications.Notifications.IdRole)) === entry.id
                    && sourceFor(index) === entry.source) {
                inbox.close(index);
                return;
            }
        }
    }

    function openSystemSettings() {
        Kcm.KCMLauncher.openSystemSettings("kcm_notifications");
    }
}
