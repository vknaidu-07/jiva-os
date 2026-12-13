import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design
import "Finance.js" as Finance
import "GitHubProjects.js" as GitHub

FocusScope {
    id: home
    objectName: "jivaHome"

    required property var configuration
    property var media: null
    property var audio: null
    property bool supportsOnlineLyrics: false
    property var quoteConnector: null
    property var github: null
    property var gmail: null
    property var alerts: null
    property var quickControls: null
    property var launchCatalog: null
    property var systemOverlay: null
    readonly property alias financeWatchlist: finances
    property string financeNotice: ""
    property bool waitingForLauncher: false
    property real reservedBottom: 0
    property string workspaceId: ""
    readonly property real usableHeight: Math.max(1, height - reservedBottom)
    readonly property bool reducedMotion: configuration.reducedMotion
    readonly property bool audioEnabled: configuration.audioVisualizer !== false
    readonly property bool compact: width < 900 || usableHeight < 640
    readonly property bool singleColumn: width < 500
    readonly property var sharedLayout: Design.decode(configuration.panelLayout, ({}))
    readonly property var workspaceLayouts: Design.decode(configuration.workspaceLayouts, ({}))
    readonly property bool workspaceReady: /^[A-Za-z0-9{}-]{1,128}$/.test(workspaceId)
    readonly property var workspaceLayout: workspaceReady ? workspaceLayouts[workspaceId] : null
    readonly property bool usingWorkspaceLayout: workspaceLayout?.enabled === true
    readonly property var savedLayout: usingWorkspaceLayout ? (workspaceLayout.panels ?? ({})) : sharedLayout
    property bool overviewShown: false
    property bool editing: false
    property var adjustment: null
    property date currentTime: new Date()
    readonly property string displayFont: lettering.status === FontLoader.Ready ? lettering.name : "Sans Serif"
    property int projectIndex: -1
    property string dialogPage: ""
    readonly property bool financeDialogOpened: dialog.opened && dialogPage === "finance"
    readonly property bool gmailDialogOpened: dialog.opened && dialogPage === "gmail"
    readonly property bool controlsDialogOpened: dialog.opened && dialogPage === "controls"
    readonly property bool projectsDialogOpened: dialog.opened && ["projects", "editProject", "githubAccess"].includes(dialogPage)
    readonly property bool githubAccessOpened: dialog.opened && dialogPage === "githubAccess"
    readonly property var githubSources: GitHub.sources(personal.projects)
    property string validation: ""

    onWorkspaceIdChanged: {
        adjustment = null;
        editing = false;
    }

    FontLoader {
        id: lettering
        source: Qt.resolvedUrl("../fonts/Michroma-Regular.ttf")
    }
    FontLoader { source: Qt.resolvedUrl("../fonts/Inter.ttf") }

    PersonalState {
        id: personal
        configuration: home.configuration
    }

    LauncherPopup {
        id: launchPopup
        home: home
        catalog: home.launchCatalog
        personal: personal
    }

    Weather {
        id: weatherService
        configuration: home.configuration
        overviewVisible: home.overviewShown
    }

    FinanceWatchlist {
        id: finances
        configuration: home.configuration
        connector: home.quoteConnector
    }

    function markActivity() {
        if (idleClock.running)
            idleClock.restart();
    }

    function reveal() {
        if (!overviewShown) {
            currentTime = new Date();
            overviewShown = true;
        }
        markActivity();
    }

    function hide() {
        launchPopup.close();
        dialog.close();
        editing = false;
        overviewShown = false;
    }

    function openLauncher(useWindow) {
        if (!launchCatalog)
            return;
        dialog.close();
        launchPopup.external = Boolean(useWindow && systemOverlay);
        if (launchPopup.external)
            systemOverlay.showSurface(launchPopup.width, launchPopup.height);
        launchPopup.open();
    }

    function openDockLauncher() {
        if (launchPopup.visible) {
            launchPopup.close();
            return;
        }
        if (dialog.visible && dialog.external) {
            dialog.close();
            return;
        }
        if (launchCatalog) {
            openLauncher(true);
        } else {
            waitingForLauncher = !waitingForLauncher;
        }
    }

    onLaunchCatalogChanged: {
        if (launchCatalog && waitingForLauncher) {
            waitingForLauncher = false;
            openDockLauncher();
        }
    }

    function dismissSystemOverlay() {
        if (launchPopup.external)
            launchPopup.close();
        if (dialog.external)
            dialog.close();
    }

    function openDialog(page, index, useWindow) {
        dialogPage = page;
        projectIndex = index === undefined ? -1 : index;
        validation = "";
        dialog.external = Boolean(useWindow && systemOverlay);
        if (dialog.external)
            systemOverlay.showSurface(dialog.width, dialog.height);
        dialog.open();
    }

    function projectProgress(project) {
        const address = GitHub.reference(project.github);
        if (!address)
            return { address: "", ratio: project.done / project.total, label: project.done + "/" + project.total };
        const remote = github?.state.progress?.[address];
        const loaded = Number.isInteger(remote?.total);
        return {
            address: address,
            ratio: loaded && remote.total > 0 ? remote.done / remote.total : 0,
            label: loaded && remote.total ? remote.done + "/" + remote.total : loaded ? "0 issues" : "–",
            title: remote?.title || "",
            error: remote?.error || github?.state.error || "",
            checked: remote?.checked ?? 0
        };
    }

    function defaultPanel(key) {
        const w = width;
        const h = usableHeight;
        if (compact) {
            const margin = 24;
            const gap = 18;
            const column = singleColumn ? w - 2 * margin : (w - 2 * margin - gap) / 2;
            const start = Math.min(380, h * 0.57);
            const entries = ["weather", "alerts", "today", "mail", "projects", "finance", "music"];
            const index = entries.indexOf(key);
            if (key === "music")
                return Qt.rect(margin, start + (singleColumn ? 6 : 3) * 151, w - margin * 2, 124);
            const x = margin + (singleColumn ? 0 : index % 2 * (column + gap));
            const y = start + (singleColumn ? index : Math.floor(index / 2)) * 151;
            return Qt.rect(x, y, column, 133);
        }

        const sidebar = Design.clamp(w * 0.216, 194, 348);
        const outer = 0.046 * w;
        const right = w - sidebar - outer;
        const shortHeight = Math.max(104, Math.round(h * 0.107 + 14));
        const tall = Math.round(h * 0.141 + 35);
        const musicWidth = Math.min(790, w * 0.51);
        switch (key) {
        case "weather":  return Qt.rect(outer + 16, h * 0.095, sidebar - 16, shortHeight);
        case "alerts":   return Qt.rect(right, h * 0.095, sidebar - 16, shortHeight);
        case "today":    return Qt.rect(outer, h * 0.30, sidebar, tall);
        case "mail":     return Qt.rect(right, h * 0.30, sidebar, tall);
        case "projects": return Qt.rect(outer, h * 0.55, sidebar, tall);
        case "finance":  return Qt.rect(right, h * 0.55, sidebar, tall);
        default:
            return Qt.rect((w - musicWidth) / 2, h - 52 - shortHeight, musicWidth, shortHeight);
        }
    }

    function panelBounds(key, area) {
        const original = defaultPanel(key);
        return Design.boundedRect(area, width, usableHeight - 32, key === "music" ? 290 : 175,
                                  Math.min(original.height, 130));
    }

    function panelRect(key) {
        if (adjustment && adjustment.key === key)
            return adjustment.current;
        const stored = savedLayout[key];
        if (compact || !stored || ![stored.x, stored.y, stored.w, stored.h].every(Number.isFinite))
            return defaultPanel(key);
        return panelBounds(key, Qt.rect(stored.x * width, stored.y * height,
                                        stored.w * width, stored.h * height));
    }

    function setWorkspaceLayout(enabled) {
        if (!workspaceReady || enabled === usingWorkspaceLayout)
            return;
        adjustment = null;
        editing = false;
        const layouts = Object.assign({}, workspaceLayouts);
        layouts[workspaceId] = { enabled: enabled, panels: workspaceLayout?.panels ?? sharedLayout };
        configuration.workspaceLayouts = JSON.stringify(layouts);
    }

    function removeWorkspaceLayout(id) {
        if (!Object.prototype.hasOwnProperty.call(workspaceLayouts, id))
            return;
        const layouts = Object.assign({}, workspaceLayouts);
        delete layouts[id];
        configuration.workspaceLayouts = JSON.stringify(layouts);
    }

    function saveLayout(panels) {
        if (usingWorkspaceLayout) {
            const layouts = Object.assign({}, workspaceLayouts);
            layouts[workspaceId] = { enabled: true, panels: panels };
            configuration.workspaceLayouts = JSON.stringify(layouts);
        } else {
            configuration.panelLayout = JSON.stringify(panels);
        }
    }

    function movePanel(key, delta, resizing, finished) {
        if (finished) {
            if (!adjustment || adjustment.key !== key)
                return;
            const bounds = adjustment.current;
            const next = Object.assign({}, savedLayout);
            next[key] = { x: bounds.x / width, y: bounds.y / height,
                          w: bounds.width / width, h: bounds.height / height };
            saveLayout(next);
            adjustment = null;
            return;
        }
        if (!editing || compact)
            return;
        const start = adjustment && adjustment.key === key ? adjustment.start : panelRect(key);
        const next = resizing
            ? Qt.rect(start.x, start.y,
                      Math.min(start.width + delta.x, width - 12 - start.x),
                      Math.min(start.height + delta.y, usableHeight - 44 - start.y))
            : Qt.rect(start.x + delta.x, start.y + delta.y, start.width, start.height);
        adjustment = { key: key, start: start, current: panelBounds(key, next) };
    }

    Keys.onSpacePressed: (event) => {
        if (launchCatalog && (event.modifiers & Qt.ControlModifier)) {
            openLauncher();
            event.accepted = true;
        } else if (!overviewShown) {
            reveal();
            event.accepted = true;
        }
    }
    Keys.onEscapePressed: (event) => {
        hide();
        event.accepted = true;
    }
    onCompactChanged: {
        if (compact) {
            editing = false;
            adjustment = null;
        }
    }

    Timer {
        id: idleClock
        interval: Math.max(5, Math.min(300, home.configuration.panelTimeout)) * 1000
        running: home.overviewShown && !home.configuration.keepPanelsVisible && !home.editing &&
                 !dialog.opened && !launchPopup.opened && !financeDrop.containsDrag
        repeat: true
        onTriggered: home.hide()
    }

    Timer {
        id: financeNoticeTimer
        interval: 3200
        onTriggered: home.financeNotice = ""
    }

    QuoteDrop {
        id: financeDrop
        objectName: "jivaFinanceDrop"
        anchors.fill: parent
        z: 30
        enabled: !home.editing && !launchPopup.opened && !dialog.opened
        onContainsDragChanged: {
            if (containsDrag)
                home.reveal();
        }
        onQuotesDropped: (codes) => {
            const added = finances.add(codes);
            home.financeNotice = added > 1 ? added + " quotes added" : added === 1 ? "Quote added"
                : finances.symbols.length >= Finance.maxSymbols ? "Watchlist full" : "Already on watchlist";
            financeNoticeTimer.restart();
            home.reveal();
        }
    }

    Timer {
        interval: 1000
        running: home.overviewShown
        repeat: true
        onTriggered: home.currentTime = new Date()
    }

    Rectangle {
        anchors.fill: parent
        color: Design.color.background
    }

    Canvas {
        anchors.fill: parent
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const context = getContext("2d");
            context.clearRect(0, 0, width, height);
            const light = context.createRadialGradient(width * 0.52, height * 0.47, 5,
                                                        width * 0.52, height * 0.47, width * 0.57);
            light.addColorStop(0, "#151517");
            light.addColorStop(0.6, "#0a0a0b");
            light.addColorStop(1, "#050506");
            context.fillStyle = light;
            context.fillRect(0, 0, width, height);
            const lower = context.createLinearGradient(0, height * 0.75, width * 0.16, height);
            lower.addColorStop(0, "rgba(100, 100, 106, 0.12)");
            lower.addColorStop(1, "rgba(20, 20, 22, 0)");
            context.fillStyle = lower;
            context.beginPath();
            context.moveTo(0, height);
            context.bezierCurveTo(width * 0.11, height * 0.61, width * 0.31, height, width * 0.59, height);
            context.closePath();
            context.fill();
            const upper = context.createLinearGradient(width, 0, width * 0.71, height * 0.21);
            upper.addColorStop(0, "rgba(90, 90, 96, 0.09)");
            upper.addColorStop(1, "rgba(20, 20, 22, 0)");
            context.fillStyle = upper;
            context.beginPath();
            context.moveTo(width, 0);
            context.bezierCurveTo(width * 0.83, height * 0.23, width * 0.68, height * 0.13, width * 0.51, 0);
            context.closePath();
            context.fill();
        }
    }

    Sculpture {
        id: sculpture
        diameter: home.compact ? Math.min(home.width * 0.54, home.height * 0.36)
                              : Math.min(home.width * 0.37, home.height * 0.58)
        width: Math.min(home.width, diameter * 1.69)
        height: Math.min(home.height, diameter * 1.29)
        x: (home.width - width) / 2
        y: home.height * (home.compact && home.overviewShown ? 0.34 : 0.48) - height / 2
        reducedMotion: home.reducedMotion
        intensity: home.configuration.particleIntensity / 100
        playbackPulse: home.audio?.bass ?? 0
        Behavior on y { enabled: !home.reducedMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: wallpaperInput
        objectName: "jivaWallpaperInput"
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        onPressed: (mouse) => {
            home.forceActiveFocus();
            home.markActivity();
            sculpture.react(Qt.point(mouse.x, mouse.y), true);
        }
        onPositionChanged: (mouse) => {
            if (pressed)
                sculpture.react(Qt.point(mouse.x, mouse.y), true);
            home.markActivity();
        }
        onClicked: home.reveal()
        onReleased: {
            sculpture.held = false;
            home.markActivity();
        }
        onCanceled: sculpture.held = false
    }

    Flickable {
        id: overview
        objectName: "jivaOverview"
        anchors.fill: parent
        anchors.bottomMargin: home.reservedBottom
        contentWidth: width
        contentHeight: home.compact ? home.defaultPanel("music").y + 186 : height
        interactive: home.compact && home.overviewShown
        enabled: home.overviewShown
        visible: home.overviewShown || opacity > 0
        opacity: home.overviewShown ? 1 : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onMovementStarted: home.markActivity()
        onContentYChanged: if (moving) home.markActivity()
        Behavior on opacity {
            enabled: !home.reducedMotion
            NumberAnimation { duration: home.overviewShown ? 310 : 220; easing.type: Easing.OutCubic }
        }

        Column {
            width: parent.width
            y: home.compact ? 20 : home.height * 0.027
            spacing: 5

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "JIVA"
                color: Design.color.text
                font.family: home.displayFont
                font.pixelSize: home.compact ? 13 : 22
                font.letterSpacing: 8
            }
            Text {
                objectName: "jivaClock"
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(home.currentTime, "HH:mm")
                color: Design.color.text
                font.family: home.displayFont
                font.pixelSize: home.compact ? 40 : Design.clamp(home.height * 0.066, 40, 66)
                font.letterSpacing: 3
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(home.currentTime, "ddd dd MMM yyyy").toUpperCase()
                color: Design.color.secondary
                font.family: Design.bodyFont
                font.pixelSize: home.compact ? 10 : 12
                font.letterSpacing: 3
            }
        }

        component HomePanel: PanelFrame {
            id: tile
            editing: home.editing
            headingFont: home.displayFont
            inset: home.height < 760 || home.compact ? 12 : 16
            onActivity: home.markActivity()
            onAdjust: (key, delta, resizing, finished) => home.movePanel(key, delta, resizing, finished)
            readonly property rect bounds: home.panelRect(key)
            x: bounds.x
            y: bounds.y + settle
            width: bounds.width
            height: bounds.height
            z: inMotion ? 3 : 0
            property real settle: home.overviewShown ? 0 : 14
            Behavior on settle {
                enabled: !home.reducedMotion
                SequentialAnimation {
                    PauseAnimation { duration: home.overviewShown ? tile.order * 18 : 0 }
                    NumberAnimation { duration: home.overviewShown ? 290 : 210; easing.type: Easing.OutCubic }
                }
            }
        }

        component PanelMessage: Text {
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: Design.color.secondary
            font.family: Design.bodyFont
            font.pixelSize: 13
        }

        HomePanel {
            objectName: "jivaWeather"
            key: "weather"
            title: "WEATHER"
            auxiliary: weatherService.forecast && weatherService.forecastError ? "Stale" : ""
            PanelMessage { text: weatherService.summary() }
            JivaButton {
                text: weatherService.configured ? weatherService.location.label.split(",")[0] : "Choose city"
                implicitHeight: 34
                quiet: true
                objectName: "jivaWeatherButton"
                onClicked: home.openDialog("weather")
            }
        }

        HomePanel {
            key: "alerts"
            title: "ALERTS"
            order: 1
            PanelMessage {
                readonly property int count: home.alerts?.entries?.length ?? 0
                text: count ? (count === 1 ? "1 alert" : count + " alerts")
                    : home.alerts?.allowed?.length ? "No recent alerts" : "No enabled sources"
            }
            JivaButton {
                text: "Open alerts"
                implicitHeight: 34
                quiet: true
                onClicked: home.openDialog("alerts")
            }
        }

        HomePanel {
            objectName: "jivaToday"
            key: "today"
            title: "TODAY"
            auxiliary: personal.tasks.length ? personal.completed + " / " + personal.tasks.length : ""
            order: 2
            PanelMessage { visible: personal.tasks.length === 0; text: "Make a list for today" }
            Repeater {
                model: personal.tasks.slice(0, home.height < 760 || home.compact ? 1 : 2)
                JivaCheck {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 32
                    text: modelData.text
                    checked: modelData.done
                    onClicked: {
                        personal.toggleTask(index);
                        home.markActivity();
                    }
                }
            }
            JivaButton {
                objectName: "jivaTasksButton"
                text: personal.tasks.length ? "Manage tasks" : "+ Add a task"
                implicitHeight: 34
                quiet: true
                onClicked: home.openDialog("tasks")
            }
        }

        HomePanel {
            key: "mail"
            title: "GMAIL"
            order: 3
            PanelMessage {
                text: {
                    const inbox = home.gmail?.state;
                    if (!inbox?.connected)
                        return "Inbox disconnected";
                    if (inbox.reconnect)
                        return "Reconnect Gmail";
                    if (inbox.error)
                        return "Inbox needs attention";
                    return Number.isInteger(inbox.unread) ? (inbox.unread === 1 ? "1 unread" : inbox.unread + " unread") : "Checking inbox…";
                }
            }
            JivaButton {
                objectName: "jivaGmailButton"
                text: home.gmail?.state.connected ? "View inbox" : "Set up Gmail"
                quiet: true
                onClicked: home.openDialog("gmail")
            }
        }

        HomePanel {
            objectName: "jivaProjects"
            key: "projects"
            title: "MY PROJECTS"
            order: 4
            PanelMessage { visible: personal.projects.length === 0; text: "Track your milestones" }
            Repeater {
                model: personal.projects.slice(0, home.height < 760 || home.compact ? 1 : 2)
                Item {
                    id: summary
                    required property int index
                    required property var modelData
                    readonly property var progress: home.projectProgress(modelData)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 29
                    RowLayout {
                        anchors.fill: parent
                        Text {
                            Layout.fillWidth: true
                            text: summary.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Design.color.text
                            font.family: Design.bodyFont
                            font.pixelSize: 13
                        }
                        Rectangle {
                            Layout.preferredWidth: 49
                            Layout.preferredHeight: 3
                            radius: 2
                            color: Design.color.edge
                            Rectangle {
                                width: parent.width * summary.progress.ratio
                                height: parent.height
                                radius: 2
                                color: Design.color.accent
                            }
                        }
                        Text {
                            text: summary.progress.label
                            color: Design.color.secondary
                            font.family: Design.bodyFont
                            font.pixelSize: 11
                        }
                    }
                }
            }
            JivaButton {
                objectName: "jivaProjectsButton"
                text: "Manage projects"
                implicitHeight: 34
                quiet: true
                onClicked: home.openDialog("projects")
            }
        }

        HomePanel {
            key: "finance"
            title: "WATCHLIST"
            order: 5
            auxiliary: financeDrop.containsDrag ? "Release to add" : home.financeNotice
            PanelMessage {
                visible: finances.symbols.length === 0
                text: "Drag a quote from Google Finance"
            }

            Repeater {
                model: finances.symbols.slice(0, 2)
                RowLayout {
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 6
                    JivaButton {
                        objectName: "jivaWatchlistQuote"
                        text: parent.modelData
                        Layout.fillWidth: true
                        implicitHeight: 24
                        quiet: true
                        onClicked: finances.open(parent.modelData)
                    }
                    Text {
                        readonly property string price: finances.priceLabel(parent.modelData)
                        visible: price.length > 0
                        text: price
                        color: Design.color.secondary
                        font.family: Design.bodyFont
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        Layout.maximumWidth: parent.width * 0.48
                    }
                }
            }
            JivaButton {
                objectName: "jivaOpenWatchlist"
                text: "Manage watchlist"
                implicitHeight: 28
                quiet: true
                onClicked: home.openDialog("finance")
            }
        }

        HomePanel {
            key: "music"
            title: "MUSIC"
            order: 6
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Image {
                    Layout.preferredWidth: 39
                    Layout.preferredHeight: 39
                    visible: status === Image.Ready && parent.width > 325
                    source: home.media ? home.media.artwork : ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 90
                    sourceSize.height: 90
                }
                PanelMessage {
                    text: home.media && home.media.title.length
                        ? home.media.title + (home.media.artist.length ? "  ·  " + home.media.artist : "")
                        : "Start music in your player"
                }
                JivaButton {
                    visible: Boolean(home.media && home.media.canPrevious && parent.width > 400)
                    text: "⏮"
                    Accessible.name: "Previous track"
                    implicitHeight: 34
                    quiet: true
                    onClicked: home.media.previous()
                }
                JivaButton {
                    visible: Boolean(home.media && home.media.canToggle)
                    text: home.media && home.media.playing ? "Pause" : "Play"
                    implicitHeight: 34
                    onClicked: home.media.toggle()
                }
                JivaButton {
                    visible: Boolean(home.media && home.media.canNext && parent.width > 400)
                    text: "⏭"
                    Accessible.name: "Next track"
                    implicitHeight: 34
                    quiet: true
                    onClicked: home.media.next()
                }
                JivaButton {
                    objectName: "jivaOpenMusic"
                    text: "Visualizer"
                    implicitHeight: 34
                    quiet: true
                    onClicked: home.openDialog("music")
                }
            }
        }

        Row {
            x: parent.width - width - 24
            y: home.compact ? overview.contentHeight - 54 : home.usableHeight - 45
            spacing: 6
            JivaButton {
                objectName: "jivaOpenLauncher"
                visible: Boolean(home.launchCatalog)
                text: "Apps"
                quiet: true
                onClicked: home.openLauncher()
            }
            JivaButton {
                objectName: "jivaLayoutLock"
                visible: !home.compact
                text: home.editing ? "Lock layout" : "Edit layout"
                quiet: !home.editing
                LayoutMirroring.enabled: false
                onClicked: {
                    home.editing = !home.editing;
                    home.markActivity();
                }
            }
            JivaButton {
                objectName: "jivaOpenQuickControls"
                text: "Controls"
                quiet: true
                onClicked: home.openDialog("controls")
            }
            JivaButton {
                objectName: "jivaPreferencesButton"
                text: "Preferences"
                quiet: true
                onClicked: home.openDialog("preferences")
            }
            JivaButton {
                text: "Hide"
                quiet: true
                onClicked: home.hide()
            }
        }
    }

    HomeDialog {
        id: dialog
        home: home
        personal: personal
        weather: weatherService
        onClosed: {
            if (dialog.external && home.systemOverlay)
                home.systemOverlay.visible = false;
            dialog.external = false;
            home.markActivity();
        }
    }
}
