import QtQuick

Item {
    id: timeline
    required property var media
    property string catalogText: "[]"
    property string onlineText: "[]"
    visible: false

    readonly property var catalog: parseCatalog(catalogText)
    readonly property var importedCues: trackCues(catalog, media?.title, media?.artist)
    readonly property var cues: importedCues.length ? importedCues : normalizeCues(parseCatalog(onlineText))
    readonly property real positionMs: Number(media?.player?.position ?? 0) / 1000
    readonly property int currentIndex: findCue(cues, positionMs)
    readonly property string previous: currentIndex > 0 ? cues[currentIndex - 1][1] : ""
    readonly property string current: currentIndex >= 0 ? cues[currentIndex][1] : ""
    readonly property string next: currentIndex >= 0 && currentIndex + 1 < cues.length ? cues[currentIndex + 1][1] : ""
    readonly property var segments: currentIndex >= 0 ? cues[currentIndex][2] : null
    readonly property int wordIndex: segments ? findCue(segments, positionMs - cues[currentIndex][0]) : -1
    readonly property var highlighted: segments ? highlightParts(segments, wordIndex) : null

    function normalized(value) {
        return String(value ?? "").trim().toLowerCase();
    }

    function parseCatalog(text) {
        if (text.length > 96000)
            return [];
        try {
            const value = JSON.parse(text);
            return Array.isArray(value) ? value : [];
        } catch (_) {
            return [];
        }
    }

    function trackCues(tracks, title, artist) {
        if (!title || !artist)
            return [];
        const name = normalized(title);
        const performer = normalized(artist);
        const track = tracks.find(item => item && normalized(item.title) === name && normalized(item.artist) === performer);
        if (!track || !Array.isArray(track.cues))
            return [];
        return normalizeCues(track.cues);
    }

    function normalizeCues(cues) {
        const lines = [];
        for (const cue of cues) {
            if (!Array.isArray(cue) || !Number.isFinite(cue[0]) || cue[0] < 0)
                continue;
            const content = cue[1];
            if (typeof content === "string" && content.length <= 200) {
                lines.push([cue[0], content, null]);
            } else if (Array.isArray(content) && content.length > 0 && content.length <= 200 &&
                       content.every((part, index) => Array.isArray(part) && Number.isFinite(part[0]) &&
                           part[0] >= 0 && (index === 0 || part[0] > content[index - 1][0]) &&
                           typeof part[1] === "string" && part[1].length > 0 && part[1].length <= 400)) {
                const line = content.map(part => part[1]).join("");
                if (line.length <= 400 && Array.from(line).length <= 200)
                    lines.push([cue[0], line, content]);
            }
        }
        return lines.sort((a, b) => a[0] - b[0]);
    }

    function highlightParts(parts, active) {
        const words = parts.map(part => part[1]);
        return [words.slice(0, Math.max(0, active)).join(""), words[active] ?? "", words.slice(active + 1).join("")];
    }

    function findCue(items, position) {
        let low = 0;
        let high = items.length;
        while (low < high) {
            const middle = Math.floor((low + high) / 2);
            if (items[middle][0] <= position)
                low = middle + 1;
            else
                high = middle;
        }
        return low - 1;
    }

    Timer {
        interval: 110
        running: timeline.cues.length > 0 && Boolean(timeline.media?.playing)
        triggeredOnStart: true
        repeat: true
        onTriggered: timeline.media.player?.updatePosition()
    }
}
