import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "Design.js" as Design

Item {
    id: prices
    visible: false
    property bool active: false
    property var codes: []
    property var state: ({})
    property bool pending: false
    property int revision: 0
    property int requestedRevision: -1
    property double lastRefresh: 0
    onCodesChanged: revision++
    onActiveChanged: {
        if (active)
            invoke("Status");
    }

    function invoke(method, argument) {
        if (pending)
            return false;
        pending = true;
        DBus.SessionBus.asyncCall({
            service: "org.jiva.GoogleQuotes1",
            path: "/Watchlist",
            iface: "org.jiva.GoogleQuotes1",
            member: method,
            signature: argument === undefined ? "()" : "(s)",
            arguments: argument === undefined ? [] : [argument]
        }, reply => {
            const next = Design.decode(reply.value, null);
            if (method === "Status" && state.checked && next && !next.checked && next.connected)
                requestedRevision = -1;
            state = next ?? Object.assign({}, state, { busy: "", error: "Jiva could not read the Google connection status." });
            pending = false;
        }, () => {
            state = Object.assign({}, state, { busy: "", error: "Jiva could not reach its Google quote service." });
            pending = false;
        });
        return true;
    }

    function refresh(force) {
        if (!state.connected || state.busy || (!codes.length && !state.sheet))
            return;
        if (force || requestedRevision !== revision || Date.now() - lastRefresh >= 300000) {
            if (invoke("Refresh", JSON.stringify(codes))) {
                requestedRevision = revision;
                lastRefresh = Date.now();
            }
        }
    }

    function connectGoogle() {
        if (invoke("Connect", JSON.stringify(codes))) {
            requestedRevision = revision;
            lastRefresh = Date.now();
        }
    }

    Timer {
        interval: 650
        running: prices.active || Boolean(prices.state.busy)
        repeat: true
        onTriggered: {
            if (prices.state.busy)
                prices.invoke("Status");
            else if (prices.active)
                prices.refresh(false);
        }
    }
}
