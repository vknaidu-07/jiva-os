import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: artwork
    required property bool playing
    required property string reportedUrl
    property string cachedUrl: ""
    property int generation: 0
    readonly property string localUrl: !playing ? "" : /^file:\//.test(reportedUrl) ? reportedUrl : cachedUrl
    visible: false

    function update() {
        generation += 1;
        cachedUrl = "";
        fetch.restart();
    }

    onPlayingChanged: update()
    onReportedUrlChanged: update()
    Component.onCompleted: update()

    Timer {
        id: fetch
        interval: 180
        onTriggered: {
            const url = artwork.reportedUrl;
            if (!artwork.playing || !/^https:\/\/(i\.scdn\.co|open\.spotify\.com)\/image\/[a-f0-9]{40}$/.test(url))
                return;
            const generation = artwork.generation;
            DBus.SessionBus.asyncCall({
                service: "org.jiva.AlbumArt1",
                path: "/AlbumArt",
                iface: "org.jiva.AlbumArt1",
                member: "Resolve",
                signature: "(s)",
                arguments: [url]
            }, reply => {
                const local = String(reply.value ?? "");
                if (artwork.generation === generation && /^file:\//.test(local))
                    artwork.cachedUrl = local;
            }, () => {});
        }
    }
}
