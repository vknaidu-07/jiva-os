.pragma library

var maxSymbols = 40;

function symbol(value) {
    if (typeof value !== "string")
        return "";
    const code = value.trim().toUpperCase();
    return /^[A-Z0-9.^][A-Z0-9.^=_-]{0,31}(?::[A-Z][A-Z0-9._-]{0,15})?$/.test(code) ? code : "";
}

function readQuoteLink(value) {
    const match = /^https:\/\/(?:www\.)?google\.com\/finance\/(?:u\/\d{1,3}\/)?(?:beta\/)?quote\/([^\s\/?#]+)\/?(?:[?#][^\s]*)?$/i.exec(String(value).trim());
    if (!match)
        return "";
    try {
        return symbol(decodeURIComponent(match[1]));
    } catch (_) {
        return "";
    }
}

function quoteLink(code) {
    return "https://www.google.com/finance/quote/" + encodeURIComponent(code).replace(/%3A/gi, ":");
}

function symbolsFromDrag(event) {
    const candidates = event.hasUrls ? Array.from(event.urls) : event.hasText ? [event.text] : [];
    return Array.from(new Set(candidates.slice(0, maxSymbols).map(readQuoteLink).filter(Boolean)));
}

function savedSymbols(values) {
    if (!Array.isArray(values))
        return [];
    return Array.from(new Set(values.map(symbol).filter(Boolean))).slice(0, maxSymbols);
}
