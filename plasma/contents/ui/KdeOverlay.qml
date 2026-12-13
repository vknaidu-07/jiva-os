import QtQuick
import org.kde.plasma.core as PlasmaCore

PlasmaCore.Dialog {
    id: overlay
    required property Item desktop
    signal dismissed()

    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.DialogWindow
    backgroundHints: PlasmaCore.Dialog.NoBackground
    flags: Qt.Tool | Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    visible: false

    readonly property point topLeft: desktop.mapToGlobal(Qt.point(
        (desktop.width - surface.width) / 2, (desktop.usableHeight - surface.height) / 2))
    x: Math.round(topLeft.x)
    y: Math.round(topLeft.y)

    mainItem: Item { id: surface }
    onWindowDeactivated: dismissed()

    function showSurface(width, height) {
        surface.width = width;
        surface.height = height;
        visible = true;
        requestActivate();
    }
}
