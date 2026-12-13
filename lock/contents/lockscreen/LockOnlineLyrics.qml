import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: lookup
    required property var media
    required property bool active
    property string cuesText: "[]"
    property int generation: 0
    readonly property int duration: Math.round(Number(media?.player?.length ?? 0) / 1000000)
    readonly property string requestKey: active && media?.title && media?.artist && duration >= 1 && duration <= 3600
        ? JSON.stringify([media.title, media.artist, media.player?.album ?? "", duration]) : ""
    visible: false

    onRequestKeyChanged: {
        generation += 1;
        cuesText = "[]";
        if (requestKey)
            debounce.restart();
        else
            debounce.stop();
    }

    Timer {
        id: debounce
        interval: 650
        onTriggered: {
            const generation = lookup.generation;
            DBus.SessionBus.asyncCall({
                service: "org.jiva.Lyrics1",
                path: "/Lyrics",
                iface: "org.jiva.Lyrics1",
                member: "Find",
                signature: "(sssu)",
                arguments: JSON.parse(lookup.requestKey)
            }, reply => {
                if (lookup.generation === generation)
                    lookup.cuesText = String(reply.value ?? "[]");
            }, () => {});
        }
    }
}
