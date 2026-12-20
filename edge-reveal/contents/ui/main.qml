import QtQuick
import org.kde.kwin as KWin

Item {
    id: controller

    property bool revealed: false
    property double lastNear: 0
    readonly property int revealDistance: 72
    readonly property int holdDistance: 125
    readonly property int hideDelay: 850

    KWin.DBusCall {
        id: updatePanel
        service: "org.kde.plasmashell"
        path: "/PlasmaShell"
        dbusInterface: "org.kde.PlasmaShell"
        method: "evaluateScript"
        onFailed: console.warn("Jiva could not update taskbar visibility")
    }

    function setRevealed(value) {
        if (revealed === value)
            return;
        revealed = value;
        const mode = value ? "none" : "autohide";
        updatePanel.arguments = [
            '(function () { panels().forEach(function (p) {' +
            'if (p.widgets("local.jiva.dock").length && p.location === "bottom")' +
            'p.hiding = "' + mode + '"; }); })();'
        ];
        updatePanel.call();
    }

    Timer {
        interval: 70
        repeat: true
        running: true
        onTriggered: {
            const screens = KWin.Workspace.screenOrder;
            if (!screens.length)
                return;
            const screen = screens[0].geometry;
            const pointer = KWin.Workspace.cursorPos;
            const inScreen = pointer.x >= screen.x && pointer.x < screen.x + screen.width &&
                pointer.y >= screen.y && pointer.y < screen.y + screen.height;
            const distance = screen.y + screen.height - 1 - pointer.y;
            const now = Date.now();
            if (inScreen && distance <= (controller.revealed ? controller.holdDistance : controller.revealDistance)) {
                controller.lastNear = now;
                controller.setRevealed(true);
            } else if (controller.revealed && now - controller.lastNear >= controller.hideDelay) {
                controller.setRevealed(false);
            }
        }
    }
}
