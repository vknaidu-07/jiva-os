import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "Design.js" as Design

Item {
    id: gmail
    visible: false
    property bool active: false
    property bool preview: false
    property bool closeRequested: false
    property bool pending: false
    property var state: ({})
    property double lastRefresh: 0
    property bool lastPreview: false

    onActiveChanged: {
        if (active)
            invoke("Status");
    }
    onPreviewChanged: {
        if (preview) {
            closeRequested = false;
            lastPreview = false;
        } else {
            const next = Object.assign({}, state);
            delete next.messages;
            state = next;
            closeRequested = true;
            lastPreview = false;
        }
    }

    function invoke(method, argument) {
        if (pending)
            return false;
        pending = true;
        DBus.SessionBus.asyncCall({
            service: "org.jiva.Gmail1",
            path: "/Inbox",
            iface: "org.jiva.Gmail1",
            member: method,
            signature: argument === undefined ? "()" : typeof argument === "boolean" ? "(b)" : "(s)",
            arguments: argument === undefined ? [] : [argument]
        }, reply => {
            const next = Design.decode(reply.value, null);
            if (next) {
                if (!preview)
                    delete next.messages;
                if (next.connected && !next.checked && !next.error && !next.busy)
                    lastRefresh = 0;
                state = next;
            } else {
                state = Object.assign({}, state, { busy: "", error: "Jiva could not read Gmail’s connection status." });
            }
            pending = false;
        }, () => {
            state = Object.assign({}, state, { busy: "", error: "Jiva could not reach its Gmail service." });
            pending = false;
        });
        return true;
    }

    function refresh(force) {
        if (!state.connected || state.reconnect || state.busy || closeRequested)
            return;
        if (force || (preview && !lastPreview) || Date.now() - lastRefresh >= 90000) {
            if (invoke("Refresh", preview)) {
                lastRefresh = Date.now();
                lastPreview = preview;
            }
        }
    }

    Timer {
        interval: 650
        repeat: true
        running: gmail.active || gmail.closeRequested || Boolean(gmail.state.busy)
        onTriggered: {
            if (gmail.closeRequested) {
                if (gmail.invoke("ClosePreview"))
                    gmail.closeRequested = false;
            } else if (gmail.state.busy) {
                gmail.invoke("Status");
            } else if (gmail.active) {
                gmail.refresh(false);
            }
        }
    }
}
