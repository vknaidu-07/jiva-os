import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design
import "GitHubProjects.js" as GitHub

Controls.Popup {
    id: dialog
    objectName: "jivaHomeDialog"
    required property var home
    required property var personal
    required property var weather

    property bool external: false

    parent: external ? home.systemOverlay.mainItem : home
    width: Math.min(home.dialogPage === "music" ? 690
        : ["finance", "alerts", "controls", "projects", "githubAccess", "gmail"].includes(home.dialogPage) ? 610 : 500, home.width - 32)
    height: Math.min(home.dialogPage === "controls" ? 560 : 474, home.usableHeight - 32)
    x: external ? 0 : Math.round((home.width - width) / 2)
    y: external ? 0 : Math.round((home.usableHeight - height) / 2)
    padding: 22
    modal: true
    focus: true
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    dim: !external

    background: Rectangle {
        color: "#171719"
        border.color: Design.color.edge
        radius: 24
    }

    Controls.Overlay.modal: Rectangle { color: "#b0000000" }

    QuoteDrop {
        anchors.fill: dialog.contentItem
        parent: dialog.contentItem
        z: 2
        enabled: dialog.opened && home.dialogPage === "finance"
        onQuotesDropped: (codes) => {
            home.financeWatchlist.add(codes);
            home.reveal();
        }
    }

    function pageTitle() {
        switch (home.dialogPage) {
        case "preferences": return "Preferences";
        case "tasks": return "Today";
        case "projects": return "My projects";
        case "editProject": return home.projectIndex < 0 ? "Add project" : "Edit project";
        case "githubAccess": return "GitHub access";
        case "gmail": return "Gmail";
        case "weather": return "Weather";
        case "music": return "Music";
        case "finance": return "Watchlist";
        case "controls": return "Quick controls";
        default: return "Alerts";
        }
    }

    component BodyText: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: Design.color.secondary
        font.family: Design.bodyFont
        font.pixelSize: 13
        lineHeight: 1.22
    }

    component RowLabel: BodyText {
        Layout.fillWidth: true
        color: Design.color.text
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: dialog.pageTitle()
                color: Design.color.text
                font.family: home.displayFont
                font.pixelSize: 17
                elide: Text.ElideRight
            }
            JivaButton {
                objectName: "jivaDialogClose"
                text: "Close"
                quiet: true
                onClicked: dialog.close()
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Design.color.subtleEdge }

        Controls.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

            Loader {
                width: parent ? parent.width : 0
                sourceComponent: {
                    switch (home.dialogPage) {
                    case "preferences": return preferencesPage;
                    case "tasks": return tasksPage;
                    case "projects": return projectsPage;
                    case "editProject": return projectEditor;
                    case "githubAccess": return githubAccessPage;
                    case "gmail": return gmailPage;
                    case "weather": return weatherPage;
                    case "music": return musicPage;
                    case "finance": return watchlistPage;
                    case "controls": return quickControlsPage;
                    default: return alertsPage;
                    }
                }
                active: dialog.visible
            }
        }
    }

    Component {
        id: musicPage
        MusicPage { home: dialog.home }
    }

    Component {
        id: watchlistPage
        WatchlistPage { watchlist: dialog.home.financeWatchlist }
    }

    Component {
        id: gmailPage
        GmailPage { gmail: dialog.home.gmail }
    }

    Component {
        id: preferencesPage
        ColumnLayout {
            spacing: 13
            RowLayout {
                Layout.fillWidth: true
                RowLabel { text: "Keep panels visible" }
                Controls.Switch {
                    objectName: "jivaKeepVisible"
                    Accessible.name: "Keep panels visible"
                    checked: home.configuration.keepPanelsVisible
                    onToggled: home.configuration.keepPanelsVisible = checked
                }
            }
            RowLayout {
                Layout.fillWidth: true
                RowLabel { text: "Hide panels after inactivity (seconds)" }
                Controls.SpinBox {
                    objectName: "jivaPanelTimeout"
                    Accessible.name: "Panel timeout in seconds"
                    from: 5
                    to: 300
                    stepSize: 5
                    editable: true
                    value: home.configuration.panelTimeout
                    onValueModified: home.configuration.panelTimeout = value
                }
            }
            RowLayout {
                Layout.fillWidth: true
                RowLabel { text: "Reduced motion" }
                Controls.Switch {
                    objectName: "jivaReducedMotion"
                    Accessible.name: "Reduced motion"
                    checked: home.configuration.reducedMotion
                    onToggled: home.configuration.reducedMotion = checked
                }
            }
            RowLayout {
                Layout.fillWidth: true
                RowLabel { text: "Particle density" }
                Controls.Slider {
                    Accessible.name: "Particle density"
                    from: 35
                    to: 100
                    stepSize: 5
                    value: home.configuration.particleIntensity
                    onMoved: home.configuration.particleIntensity = Math.round(value)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: home.workspaceReady
                RowLabel { text: "Custom layout for this workspace" }
                Controls.Switch {
                    objectName: "jivaCustomWorkspaceLayout"
                    Accessible.name: "Custom layout for this workspace"
                    checked: home.usingWorkspaceLayout
                    onToggled: home.setWorkspaceLayout(checked)
                }
            }
            JivaButton {
                text: home.usingWorkspaceLayout ? "Reset this workspace’s layout" : "Reset shared layout"
                onClicked: {
                    home.saveLayout({});
                    home.editing = false;
                    dialog.close();
                }
            }
            BodyText {
                text: home.compact ? "The panels scroll on this display."
                    : "In Edit layout, drag a panel by its heading or resize it from the lower-right grip."
            }
        }
    }

    Component {
        id: tasksPage
        ColumnLayout {
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                JivaField {
                    id: newTask
                    objectName: "jivaNewTask"
                    Layout.fillWidth: true
                    placeholderText: "Add a task"
                    Accessible.name: "New task"
                    onAccepted: addTask.clicked()
                }
                JivaButton {
                    id: addTask
                    objectName: "jivaAddTask"
                    text: "Add"
                    primary: true
                    enabled: newTask.text.trim().length > 0 && personal.tasks.length < 50
                    onClicked: {
                        if (personal.addTask(newTask.text))
                            newTask.clear();
                    }
                }
            }
            BodyText { visible: personal.tasks.length === 0; text: "Your tasks are saved on this desktop." }
            BodyText { visible: personal.tasks.length >= 50; text: "This list holds up to 50 tasks. Remove a task to add another." }
            Repeater {
                model: personal.tasks
                RowLayout {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    JivaCheck {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        text: parent.modelData.text
                        checked: parent.modelData.done
                        onClicked: personal.toggleTask(parent.index)
                    }
                    JivaButton {
                        text: "Remove"
                        quiet: true
                        Accessible.name: "Remove " + parent.modelData.text
                        onClicked: personal.removeTask(parent.index)
                    }
                }
            }
        }
    }

    Component {
        id: projectsPage
        ColumnLayout {
            id: projectList
            spacing: 10
            BodyText {
                visible: personal.projects.length === 0
                text: "Track a project here or link it to GitHub."
            }
            BodyText {
                text: home.github?.state.error || (home.github?.state.busy === "checking" ? "Checking GitHub progress…" : "")
                visible: text.length > 0
            }
            Repeater {
                model: personal.projects
                ColumnLayout {
                    id: listedProject
                    required property int index
                    required property var modelData
                    readonly property var progress: home.projectProgress(modelData)
                    Layout.fillWidth: true
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        RowLabel { text: listedProject.modelData.name }
                        BodyText {
                            Layout.fillWidth: false
                            text: listedProject.progress.label
                        }
                        JivaButton {
                            visible: Boolean(listedProject.progress.address)
                            text: "GitHub"
                            quiet: true
                            Accessible.name: "Open " + listedProject.modelData.name + " on GitHub"
                            onClicked: Qt.openUrlExternally(listedProject.progress.address)
                        }
                        JivaButton {
                            text: "Edit"
                            quiet: true
                            Accessible.name: "Edit " + listedProject.modelData.name
                            onClicked: home.openDialog("editProject", listedProject.index)
                        }
                    }
                    BodyText {
                        visible: Boolean(listedProject.progress.address)
                        font.pixelSize: 12
                        text: {
                            const remote = listedProject.progress;
                            const label = remote.title ? remote.title + " · Issues" : "Issues in GitHub milestones";
                            if (remote.error)
                                return remote.checked ? "Last update · " + remote.error : remote.error;
                            return remote.checked ? label + " · Updated " + Qt.formatTime(new Date(remote.checked), "HH:mm") : label;
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Design.color.subtleEdge
                    }
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                JivaButton {
                    objectName: "jivaNewProject"
                    text: "Add project"
                    primary: true
                    enabled: personal.projects.length < 20
                    onClicked: home.openDialog("editProject")
                }
                JivaButton {
                    text: "Refresh GitHub"
                    visible: Boolean(home.github && home.githubSources.length)
                    enabled: !home.github?.pending && !home.github?.state.busy
                    quiet: true
                    onClicked: home.github.refresh(true)
                }
                JivaButton {
                    objectName: "jivaGitHubAccess"
                    text: "GitHub access"
                    visible: Boolean(home.github)
                    quiet: true
                    onClicked: home.openDialog("githubAccess")
                }
            }
        }
    }

    Component {
        id: projectEditor
        ColumnLayout {
            id: editor
            readonly property var project: home.projectIndex < 0 ? null : personal.projects[home.projectIndex]
            spacing: 11
            JivaField {
                id: projectName
                objectName: "jivaProjectName"
                Layout.fillWidth: true
                placeholderText: "Project name"
                Accessible.name: "Project name"
                text: editor.project ? editor.project.name : ""
            }
            JivaField {
                id: githubLink
                objectName: "jivaProjectGitHub"
                Layout.fillWidth: true
                maximumLength: 250
                placeholderText: "GitHub repository or milestone link (optional)"
                Accessible.name: "GitHub link"
                text: editor.project?.github ?? ""
            }
            RowLayout {
                Layout.fillWidth: true
                visible: githubLink.text.trim().length === 0
                ColumnLayout {
                    Layout.fillWidth: true
                    RowLabel { text: "Completed milestones" }
                    JivaField {
                        id: completed
                        objectName: "jivaProjectDone"
                        Layout.fillWidth: true
                        Accessible.name: "Completed milestones"
                        maximumLength: 4
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: IntValidator { bottom: 0; top: 9999 }
                        text: editor.project ? String(editor.project.done) : "0"
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    RowLabel { text: "Total milestones" }
                    JivaField {
                        id: total
                        objectName: "jivaProjectTotal"
                        Layout.fillWidth: true
                        Accessible.name: "Total milestones"
                        maximumLength: 4
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: IntValidator { bottom: 1; top: 9999 }
                        text: editor.project ? String(editor.project.total) : "1"
                    }
                }
            }
            BodyText {
                visible: home.validation.length > 0
                text: home.validation
            }
            RowLayout {
                JivaButton {
                    objectName: "jivaSaveProject"
                    text: "Save"
                    primary: true
                    onClicked: {
                        const link = githubLink.text.trim();
                        if (link && !GitHub.reference(link)) {
                            home.validation = "Enter a GitHub repository or numbered milestone link.";
                            return;
                        }
                        const done = link ? (editor.project?.done ?? 0) : completed.text;
                        const count = link ? (editor.project?.total ?? 1) : total.text;
                        if (personal.saveProject(home.projectIndex, projectName.text, done, count, link))
                            home.openDialog("projects");
                        else
                            home.validation = link ? "Enter a project name." : "Enter a name and a total of at least one. Completed milestones cannot exceed the total.";
                    }
                }
                JivaButton { text: "Back"; onClicked: home.openDialog("projects") }
                JivaButton {
                    visible: home.projectIndex >= 0
                    text: "Remove"
                    onClicked: {
                        personal.removeProject(home.projectIndex);
                        home.openDialog("projects");
                    }
                }
            }
        }
    }

    Component {
        id: githubAccessPage
        ColumnLayout {
            id: githubSettings
            readonly property bool waiting: Boolean(home.github?.pending || home.github?.state.busy)
            readonly property bool hasToken: Boolean(home.github?.state.tokenSaved || home.github?.state.sessionToken)
            spacing: 10
            BodyText {
                text: "Public repositories work without a token. For a private repo, create a fine-grained token for that repository with Issues set to read-only."
            }
            BodyText {
                text: home.github?.state.tokenSaved ? "A token is saved in your Linux wallet." :
                    home.github?.state.sessionToken ? "A token is active for this session." : "No token active."
            }
            JivaField {
                id: githubToken
                objectName: "jivaGitHubToken"
                Layout.fillWidth: true
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                maximumLength: 275
                placeholderText: "GitHub personal access token"
                Accessible.name: placeholderText
                enabled: !githubSettings.waiting
                visible: !githubSettings.hasToken
            }
            BodyText {
                text: home.github?.state.error || (home.github?.state.busy === "saving" ? "Saving in your Linux wallet…" :
                    home.github?.state.busy === "removing" ? "Removing the saved token…" : "")
                visible: text.length > 0
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                JivaButton {
                    text: "Save in wallet"
                    visible: !githubSettings.hasToken
                    primary: true
                    enabled: !githubSettings.waiting && githubToken.text.trim().length > 0
                    onClicked: {
                        if (home.github.invoke("StoreToken", githubToken.text))
                            githubToken.clear();
                    }
                }
                JivaButton {
                    text: "Use for this session"
                    visible: !githubSettings.hasToken
                    enabled: !githubSettings.waiting && githubToken.text.trim().length > 0
                    onClicked: {
                        if (home.github.invoke("UseSessionToken", githubToken.text))
                            githubToken.clear();
                    }
                }
                JivaButton {
                    text: "Remove token"
                    visible: githubSettings.hasToken
                    enabled: !githubSettings.waiting
                    quiet: true
                    onClicked: home.github.invoke("RemoveToken")
                }
                JivaButton {
                    text: "Create token on GitHub"
                    quiet: true
                    onClicked: Qt.openUrlExternally("https://github.com/settings/personal-access-tokens/new")
                }
                JivaButton {
                    text: "Back"
                    quiet: true
                    onClicked: home.openDialog("projects")
                }
            }
        }
    }

    Component {
        id: weatherPage
        ColumnLayout {
            spacing: 11
            BodyText {
                text: weather.configured ? weather.location.label
                    + (weather.forecast ? " · Updated " + Qt.formatTime(weather.lastUpdated, "HH:mm") : "")
                    : "Search for the city you want to see on your desktop."
            }
            RowLayout {
                Layout.fillWidth: true
                JivaField {
                    id: city
                    objectName: "jivaWeatherCity"
                    Layout.fillWidth: true
                    placeholderText: "City name"
                    Accessible.name: "City name"
                    onAccepted: search.clicked()
                }
                JivaButton {
                    id: search
                    objectName: "jivaWeatherSearch"
                    text: weather.searching ? "Searching…" : "Search"
                    enabled: city.text.trim().length >= 2 && !weather.searching
                    primary: true
                    onClicked: weather.search(city.text)
                }
            }
            BodyText { visible: weather.searchError.length > 0; text: weather.searchError }
            Repeater {
                model: weather.results
                JivaButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: weather.cityLabel(modelData)
                    onClicked: {
                        weather.choose(modelData);
                        dialog.close();
                    }
                }
            }
            BodyText { text: "City search and forecasts are supplied by Open-Meteo." }
            JivaButton {
                text: "Remove location"
                visible: weather.configured
                onClicked: home.configuration.weatherLocation = "{}"
            }
        }
    }

    Component {
        id: alertsPage
        AlertsPage { home: dialog.home }
    }
    Component {
        id: quickControlsPage
        QuickControlsPage { home: dialog.home }
    }
}
