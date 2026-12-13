import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "Design.js" as Design

Item {
    id: audio
    visible: false
    property bool active: false
    property bool locked: false
    property bool pending: false
    property bool ready: false
    property var bands: []
    readonly property real bass: ready ? Math.max(...bands.slice(0, 5)) : 0

    DBus.SignalWatcher {
        service: "org.freedesktop.ScreenSaver"
        path: "/ScreenSaver"
        iface: "org.freedesktop.ScreenSaver"
        function dbusActiveChanged(locked: bool) { audio.locked = locked; }
    }

    Component.onCompleted: DBus.SessionBus.asyncCall({
        service: "org.freedesktop.ScreenSaver",
        path: "/ScreenSaver",
        iface: "org.freedesktop.ScreenSaver",
        member: "GetActive",
        signature: "()"
    }, reply => { audio.locked = reply.value === true; }, () => {})

    Timer {
        running: audio.active && !audio.locked
        interval: audio.ready ? 44 : 400
        repeat: true
        triggeredOnStart: true
        onRunningChanged: {
            if (!running) {
                audio.bands = [];
                audio.ready = false;
            }
        }
        onTriggered: {
            if (audio.pending)
                return;
            audio.pending = true;
            DBus.SessionBus.asyncCall({
                service: "org.jiva.Audio1",
                path: "/Spectrum",
                iface: "org.jiva.Audio1",
                member: "ReadSpectrum",
                signature: "()"
            }, reply => {
                audio.pending = false;
                if (!running)
                    return;
                const next = Design.decode(reply.value, []);
                audio.bands = next.length === 18 ? next : [];
                audio.ready = audio.bands.length === 18;
            }, () => {
                audio.pending = false;
                audio.bands = [];
                audio.ready = false;
            });
        }
    }
}
