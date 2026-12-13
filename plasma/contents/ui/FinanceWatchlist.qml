import QtQuick
import "Design.js" as Design
import "Finance.js" as Finance

QtObject {
    objectName: "jivaFinanceWatchlist"
    required property var configuration
    property var connector: null
    readonly property var symbols: Finance.savedSymbols(Design.decode(configuration.financeSymbols, []))
    readonly property var quotes: connector?.state.quotes ?? ({})

    function add(codes) {
        const next = Finance.savedSymbols([...symbols, ...codes]);
        const added = next.length - symbols.length;
        if (added > 0)
            configuration.financeSymbols = JSON.stringify(next);
        return added;
    }

    function remove(code) {
        configuration.financeSymbols = JSON.stringify(symbols.filter(value => value !== code));
    }

    function open(code) {
        if (symbols.includes(code))
            Qt.openUrlExternally(Finance.quoteLink(code));
    }

    function priceLabel(code) {
        const quote = quotes[code];
        if (!quote)
            return "";
        return quote.currency + " " + Number(quote.price).toLocaleString(Qt.locale(), "f", 2);
    }

    function changeLabel(code) {
        const change = quotes[code]?.change;
        if (typeof change !== "number")
            return "";
        return (change > 0 ? "+" : "") + change.toLocaleString(Qt.locale(), "f", 2) + "%";
    }

    function feedStatus() {
        if (!connector)
            return "Connect Google from the Jiva Linux desktop for price updates.";
        const state = connector.state;
        if (state.error)
            return state.error;
        if (state.busy === "signingIn")
            return "Finish signing in to Google in your browser.";
        if (state.busy === "importing")
            return "Reading your Google OAuth file…";
        if (state.busy === "refreshing")
            return "Checking prices…";
        if (!state.connected)
            return "Connect Google for price updates.";
        if (!symbols.length)
            return "Google connected. Add a quote to start checking prices.";
        if (!state.checked)
            return "Waiting for prices…";
        const available = symbols.filter(code => quotes[code]).length;
        return available ? "Checked " + Qt.formatTime(new Date(state.checked), "HH:mm")
            + (available < symbols.length ? " · Some prices unavailable" : " · Quotes may be delayed")
            : "Prices are unavailable for these quotes. Try again later.";
    }
}
