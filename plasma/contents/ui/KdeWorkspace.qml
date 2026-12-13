import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    id: workspace
    visible: false
    readonly property string current: typeof desktops.currentDesktop === "string" ? desktops.currentDesktop : ""
    property var previousIds: []
    signal removed(string id)

    TaskManager.VirtualDesktopInfo {
        id: desktops
        Component.onCompleted: workspace.trackDesktopIds()
        onDesktopIdsChanged: workspace.trackDesktopIds()
    }

    function trackDesktopIds() {
        const ids = Array.from(desktops.desktopIds).filter(id => typeof id === "string" && id.length > 0);
        if (!ids.length)
            return;
        for (const id of previousIds) {
            if (!ids.includes(id))
                removed(id);
        }
        previousIds = ids;
    }
}
