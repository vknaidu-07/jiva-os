import QtQuick
import org.kde.kwin as KWin

Item {
    id: snap
    property var moving: null
    property var initialFrame
    property point initialCursor
    property real originalOpacity: 1
    property rect workArea: Qt.rect(0, 0, 1, 1)
    property point titlePoint
    property int selected: -1
    property string shortcutName: ""
    readonly property int spacing: 8
    readonly property int cardWidth: Math.max(56, Math.min(92, Math.floor((workArea.width - 88) / presets.length)))
    readonly property int trayWidth: presets.length * cardWidth + (presets.length - 1) * spacing + 24
    readonly property int trayX: Math.round((workArea.width - trayWidth) / 2)
    readonly property int trayY: 18
    readonly property int trayHeight: 96
    readonly property var presets: [
        { label: qsTr("Left half"), command: "Window Quick Tile Left", zone: Qt.rect(0, 0, 0.5, 1) },
        { label: qsTr("Top left"), command: "Window Quick Tile Top Left", zone: Qt.rect(0, 0, 0.5, 0.5) },
        { label: qsTr("Maximize"), command: "", zone: Qt.rect(0, 0, 1, 1) },
        { label: qsTr("Top right"), command: "Window Quick Tile Top Right", zone: Qt.rect(0.5, 0, 0.5, 0.5) },
        { label: qsTr("Right half"), command: "Window Quick Tile Right", zone: Qt.rect(0.5, 0, 0.5, 1) }
    ]

    function begin(window) {
        if (moving || !window.move || !window.normalWindow || !window.resizeable || window.fullScreen)
            return;
        initialFrame = window.frameGeometry;
        initialCursor = KWin.Workspace.cursorPos;
        originalOpacity = window.opacity;
        moving = window;
        refresh();
        window.opacity = originalOpacity * 0.27;
    }

    function refresh() {
        if (!moving || !moving.move)
            return;
        const frame = moving.frameGeometry;
        const cursor = KWin.Workspace.cursorPos;
        const pointerOnTitle = (cursor.x !== initialCursor.x || cursor.y !== initialCursor.y)
            && cursor.x >= frame.x - 12 && cursor.x <= frame.x + frame.width + 12
            && cursor.y >= frame.y - 12 && cursor.y <= frame.y + 42;
        // KWin keeps the mouse cursor stationary during a touchscreen drag.
        const point = pointerOnTitle ? cursor : Qt.point(frame.x + frame.width / 2, frame.y + 14);
        const output = KWin.Workspace.screenAt(point) || moving.output;
        if (!output)
            return;
        workArea = KWin.Workspace.clientArea(KWin.Workspace.MaximizeArea, output, KWin.Workspace.currentDesktop);
        titlePoint = Qt.point(point.x - workArea.x, point.y - workArea.y);
        const x = titlePoint.x - trayX - 12;
        const y = titlePoint.y;
        const slot = Math.floor(x / (cardWidth + spacing));
        const moved = Math.hypot(frame.x - initialFrame.x, frame.y - initialFrame.y) > 14;
        selected = moved && y >= trayY + 22 && y < trayY + trayHeight && slot >= 0 && slot < presets.length
            && x - slot * (cardWidth + spacing) < cardWidth ? slot : -1;
        if (selected >= 0) {
            const zone = presets[selected].zone;
            const min = moving.minSize;
            if ((selected === 2 && !moving.maximizable) || min.width > workArea.width * zone.width
                || min.height > workArea.height * zone.height)
                selected = -1;
        }
    }

    function clear() {
        if (moving && !moving.deleted)
            moving.opacity = originalOpacity;
        moving = null;
        selected = -1;
    }

    function finish() {
        const window = moving;
        const choice = selected;
        const frame = window?.frameGeometry;
        const moved = frame && Math.hypot(frame.x - initialFrame.x, frame.y - initialFrame.y) > 14;
        clear();
        if (!window || choice < 0 || !moved)
            return;
        Qt.callLater(() => {
            if (!window || window.deleted || KWin.Workspace.activeWindow !== window)
                return;
            if (choice === 2) {
                window.setMaximize(true, true);
                return;
            }
            shortcutName = presets[choice].command;
            tileWindow.call();
        });
    }

    Component.onDestruction: clear()

    KWin.DBusCall {
        id: tileWindow
        service: "org.kde.kglobalaccel"
        path: "/component/kwin"
        dbusInterface: "org.kde.kglobalaccel.Component"
        method: "invokeShortcut"
        arguments: [snap.shortcutName]
    }

    Connections {
        target: snap.moving || KWin.Workspace.activeWindow
        function onInteractiveMoveResizeStarted() { snap.begin(target); }
        function onInteractiveMoveResizeFinished() { if (snap.moving) snap.finish(); }
        function onFrameGeometryChanged() { snap.refresh(); }
    }

    Connections {
        target: KWin.Workspace
        function onWindowRemoved(window) { if (window === snap.moving) snap.clear(); }
        function onCursorPosChanged() { snap.refresh(); }
        function onCurrentDesktopChanged() { if (snap.moving) snap.clear(); }
    }

    Loader {
        active: snap.moving !== null && snap.workArea.width > 160
        sourceComponent: SnapOverlay { controller: snap }
    }
}
