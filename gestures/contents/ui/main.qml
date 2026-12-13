import QtQuick
import org.kde.kwin as KWin

Item {
    KWin.DBusCall {
        id: showOverview
        service: "org.kde.kglobalaccel"
        path: "/component/kwin"
        dbusInterface: "org.kde.kglobalaccel.Component"
        method: "invokeShortcut"
        arguments: ["Overview"]
    }

    KWin.SwipeGestureHandler {
        deviceType: KWin.SwipeGestureHandler.Device.Touchpad
        direction: KWin.SwipeGestureHandler.Direction.Up
        fingerCount: 3
        onActivated: {
            if (!KWin.Workspace.isEffectActive("overview"))
                showOverview.call();
        }
    }
}
