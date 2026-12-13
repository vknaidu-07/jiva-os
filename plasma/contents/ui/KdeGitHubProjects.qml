import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "Design.js" as Design

Item {
    id: bridge
    visible: false
    property bool active: false
    property bool showAccess: false
    property var sources: []
    readonly property string request: JSON.stringify(sources)
    property var state: ({})
    property bool pending: false
    property string lastRequest: ""
    property double refreshedAt: 0
    readonly property int automaticInterval: Math.max(300000, 90000 * sources.length)

    onActiveChanged: {
        if (active && (sources.length || showAccess))
            invoke("Status");
    }
    onShowAccessChanged: {
        if (showAccess && !state.busy)
            invoke("Status");
    }

    function invoke(method, argument) {
        if (pending)
            return false;
        pending = true;
        DBus.SessionBus.asyncCall({
            service: "org.jiva.GitHubProjects1",
            path: "/Projects",
            iface: "org.jiva.GitHubProjects1",
            member: method,
            signature: argument === undefined ? "()" : "(s)",
            arguments: argument === undefined ? [] : [argument]
        }, reply => {
            const next = Design.decode(reply.value, null);
            if (next) {
                const credentialChanged = (state.busy === "saving" || state.busy === "removing")
                    && !next.busy && !next.error;
                const sessionChanged = Boolean(state.sessionToken) !== Boolean(next.sessionToken);
                if (credentialChanged || sessionChanged) {
                    lastRequest = "";
                    refreshedAt = 0;
                } else if (method === "Status" && !state.busy && state.progress && next.progress
                        && !Object.keys(next.progress).length && next.tokenSaved === state.tokenSaved) {
                    next.progress = state.progress;
                }
                state = next;
            } else {
                state = Object.assign({}, state, { busy: "", error: "Jiva could not read GitHub progress." });
            }
            pending = false;
        }, () => {
            state = Object.assign({}, state, { busy: "", error: "Jiva could not reach its GitHub service." });
            pending = false;
        });
        return true;
    }

    function refresh(force) {
        if (!sources.length || state.busy || Date.now() < (state.retryAfter ?? 0))
            return;
        if (force || lastRequest !== request || Date.now() - refreshedAt >= automaticInterval) {
            if (invoke("Refresh", request)) {
                lastRequest = request;
                refreshedAt = Date.now();
            }
        }
    }

    Timer {
        interval: 700
        repeat: true
        running: (bridge.active && bridge.sources.length > 0) || Boolean(bridge.state.busy)
        onTriggered: {
            if (bridge.state.busy)
                bridge.invoke("Status");
            else
                bridge.refresh(false);
        }
    }
}
