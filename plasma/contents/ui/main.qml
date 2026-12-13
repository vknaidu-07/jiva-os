import QtQuick
import org.kde.plasma.plasmoid
import "." as Jiva

ContainmentItem {
    id: desktop

    Loader {
        id: mediaBridge
        asynchronous: true
        source: "KdeMedia.qml"
    }

    Loader {
        id: launcherBridge
        asynchronous: true
        Component.onCompleted: setSource("KdeLauncher.qml", { appletInterface: desktop })
    }

    Loader {
        id: audioBridge
        asynchronous: true
        source: "KdeAudio.qml"
    }

    Loader {
        id: quoteBridge
        asynchronous: true
        source: "KdeGoogleQuotes.qml"
    }

    Loader {
        id: githubBridge
        asynchronous: true
        Component.onCompleted: setSource("KdeGitHubProjects.qml", {
            active: Qt.binding(() => home.overviewShown || home.projectsDialogOpened),
            showAccess: Qt.binding(() => home.githubAccessOpened),
            sources: Qt.binding(() => home.githubSources)
        })
    }

    Loader {
        id: alertsBridge
        asynchronous: true
        Component.onCompleted: setSource("KdeAlerts.qml", { configuration: Plasmoid.configuration })
    }

    Loader {
        id: gmailBridge
        asynchronous: true
        Component.onCompleted: setSource("KdeGmail.qml", {
            active: Qt.binding(() => (home.overviewShown || home.gmailDialogOpened) && !alertsBridge.item?.locked),
            preview: Qt.binding(() => home.gmailDialogOpened && !alertsBridge.item?.locked)
        })
    }

    Connections {
        target: alertsBridge.item
        function onLockedChanged() {
            if (alertsBridge.item?.locked && home.gmailDialogOpened)
                home.hide();
        }
    }

    Loader {
        id: controlsBridge
        asynchronous: true
        source: "KdeQuickControls.qml"
    }

    Loader {
        id: workspaceBridge
        source: "KdeWorkspace.qml"
        asynchronous: true
    }

    Connections {
        target: workspaceBridge.item
        function onRemoved(id) { home.removeWorkspaceLayout(id); }
    }

    Binding {
        target: controlsBridge.item
        property: "active"
        value: home.controlsDialogOpened
        when: controlsBridge.item !== null
    }

    Binding {
        target: alertsBridge.item
        property: "primary"
        value: Plasmoid.screen === 0
        when: alertsBridge.item !== null
    }

    Binding {
        target: quoteBridge.item
        property: "active"
        value: home.overviewShown || home.financeDialogOpened
        when: quoteBridge.item !== null
    }

    Binding {
        target: quoteBridge.item
        property: "codes"
        value: home.financeWatchlist.symbols
        when: quoteBridge.item !== null
    }

    Binding {
        target: audioBridge.item
        property: "active"
        value: home.audioEnabled && !home.reducedMotion && (mediaBridge.item?.playing ?? false)
        when: audioBridge.item !== null
    }

    HomeSurface {
        id: home
        anchors.fill: parent
        reservedBottom: desktop.availableScreenRect.height > 0
            ? Math.max(0, desktop.height - desktop.availableScreenRect.y - desktop.availableScreenRect.height)
            : 0
        configuration: Plasmoid.configuration
        media: mediaBridge.item
        audio: audioBridge.item
        supportsOnlineLyrics: true
        quoteConnector: quoteBridge.item
        github: githubBridge.item
        gmail: gmailBridge.item
        workspaceId: workspaceBridge.item?.current ?? ""
        alerts: alertsBridge.item
        quickControls: controlsBridge.item
        launchCatalog: launcherBridge.item
        systemOverlay: popupWindow
    }

    KdeOverlay {
        id: popupWindow
        desktop: home
        onDismissed: home.dismissSystemOverlay()
    }

    Connections {
        target: Jiva.JivaSession
        function onLauncherRequested(screen) {
            if (Plasmoid.screen === screen)
                home.openDockLauncher();
        }
        function onControlsRequested(screen) {
            if (Plasmoid.screen === screen)
                home.openDialog("controls", -1, true);
        }
    }
}
