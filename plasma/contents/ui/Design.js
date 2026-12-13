.pragma library

var color = {
    background: "#070708",
    panel: "#ed121214",
    edge: "#46464a",
    subtleEdge: "#303035",
    text: "#e9e9eb",
    secondary: "#a3a3aa",
    accent: "#f33542",
    accentSoft: "#44171d",
    deep: "#0b0b0c"
};

var bodyFont = "Inter";

function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(value, Math.max(minimum, maximum)));
}

function decode(serialized, fallback) {
    try {
        const value = JSON.parse(serialized);
        if (Array.isArray(fallback))
            return Array.isArray(value) ? value : fallback;
        return value && typeof value === "object" && !Array.isArray(value) ? value : fallback;
    } catch (_) {
        return fallback;
    }
}

function boundedRect(rectangle, sceneWidth, sceneHeight, minimumWidth, minimumHeight) {
    const margin = 12;
    const width = clamp(rectangle.width, minimumWidth, sceneWidth - 2 * margin);
    const height = clamp(rectangle.height, minimumHeight, sceneHeight - 2 * margin);
    return Qt.rect(
        clamp(rectangle.x, margin, sceneWidth - width - margin),
        clamp(rectangle.y, margin, sceneHeight - height - margin),
        width,
        height
    );
}
