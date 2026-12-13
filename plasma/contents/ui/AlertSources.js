.pragma library

function source(value, type) {
    const name = String(value ?? "").trim().replace(/^applications:/, "").replace(/\.desktop$/, "");
    return /^[a-zA-Z0-9][a-zA-Z0-9._-]{0,159}$/.test(name) ? type + ":" + name : "";
}

function normalize(values) {
    if (!Array.isArray(values))
        return [];
    return Array.from(new Set(values.filter(value =>
        typeof value === "string" && /^(app|service):[a-zA-Z0-9][a-zA-Z0-9._-]{0,159}$/.test(value))));
}

function text(value, limit) {
    return String(value ?? "").replace(/\s+/g, " ").trim().slice(0, limit);
}

function body(value) {
    const entities = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ", "#39": "'" };
    return text(String(value ?? "").slice(0, 6000).replace(/<[^>]*>/g, " ")
        .replace(/&(amp|lt|gt|quot|apos|nbsp|#39);/g, (_, name) => entities[name]), 500);
}
