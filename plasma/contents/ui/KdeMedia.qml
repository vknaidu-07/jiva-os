import QtQuick
import org.kde.plasma.private.mpris as Mpris

Item {
    id: media
    visible: false
    readonly property var player: model.currentPlayer
    readonly property string title: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool canToggle: Boolean(player?.canControl && (playing ? player.canPause : player.canPlay))
    readonly property bool canPrevious: Boolean(player?.canControl && player.canGoPrevious)
    readonly property bool canNext: Boolean(player?.canControl && player.canGoNext)
    readonly property url artwork: {
        const source = player?.artUrl ?? "";
        return /^(file|https):/.test(source) ? source : "";
    }

    function toggle() {
        if (!canToggle)
            return;
        if (playing)
            player.Pause();
        else
            player.Play();
    }

    function previous() {
        if (canPrevious)
            player.Previous();
    }

    function next() {
        if (canNext)
            player.Next();
    }

    Mpris.Mpris2Model { id: model }
}
