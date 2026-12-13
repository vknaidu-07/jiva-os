import QtQuick
import QtQuick.Layouts
import "AlertSources.js" as Sources
import "Design.js" as Design

ColumnLayout {
    id: page
    objectName: "jivaAlertsPage"
    required property var home
    property bool managing: false
    readonly property var alerts: home.alerts
    readonly property var entries: alerts?.entries ?? []
    readonly property var allowed: alerts?.allowed ?? []
    readonly property var choices: managing && alerts ? collectChoices() : []
    spacing: 10

    function collectChoices() {
        const byId = Object.assign({}, alerts.seenSources);
        for (const app of home.launchCatalog?.apps ?? []) {
            const id = Sources.source(app.id, "app");
            if (id)
                byId[id] = app.label;
        }
        for (const application of alerts.knownApplications) {
            const id = Sources.source(application, "app");
            if (id && !byId[id])
                byId[id] = application;
        }
        for (const id of allowed) {
            if (!byId[id])
                byId[id] = id.slice(id.indexOf(":") + 1);
        }
        const query = search.text.trim().toLocaleLowerCase();
        return Object.keys(byId).filter(id => !query || (byId[id] + " " + id).toLocaleLowerCase().includes(query))
            .map(id => ({ id: id, label: byId[id] }))
            .sort((a, b) => a.label.localeCompare(b.label));
    }

    component Copy: Text {
        Layout.fillWidth: true
        color: Design.color.secondary
        font.family: Design.bodyFont
        font.pixelSize: 13
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }

    Copy {
        visible: !page.alerts?.available
        text: page.alerts ? "KDE’s notification service is unavailable."
            : "Alerts are available from the Jiva Linux desktop."
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6
        visible: Boolean(page.alerts)
        JivaButton {
            objectName: "jivaAlertSources"
            text: page.managing ? "Back to alerts" : "Manage sources"
            enabled: page.alerts?.available ?? false
            onClicked: {
                page.managing = !page.managing;
                if (page.managing)
                    page.home.launchCatalog?.refresh();
            }
        }
        JivaButton {
            text: "System notification settings"
            quiet: true
            onClicked: page.alerts.openSystemSettings()
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6
        visible: page.managing
        JivaButton {
            text: page.alerts?.soundEnabled ? "Mute chime" : "Unmute chime"
            onClicked: page.home.configuration.alertSound = !page.alerts.soundEnabled
        }
        JivaButton {
            text: "Preview sound"
            quiet: true
            onClicked: page.alerts.playSound()
        }
    }

    Copy {
        visible: page.managing
        text: "Jiva shows new alerts from the sources you allow."
    }

    JivaField {
        id: search
        objectName: "jivaAlertSourceSearch"
        Layout.fillWidth: true
        visible: page.managing
        placeholderText: "Search apps and services"
        Accessible.name: placeholderText
    }

    Repeater {
        model: page.choices
        delegate: ColumnLayout {
            id: sourceRow
            required property var modelData
            Layout.fillWidth: true
            spacing: 2
            Rectangle { Layout.fillWidth: true; height: 1; color: Design.color.subtleEdge }
            RowLayout {
                Layout.fillWidth: true
                Copy {
                    text: sourceRow.modelData.label
                    color: Design.color.text
                }
                JivaButton {
                    readonly property bool isAllowed: page.allowed.includes(sourceRow.modelData.id)
                    text: isAllowed ? "Block" : "Allow"
                    quiet: isAllowed
                    Accessible.name: text + " " + sourceRow.modelData.label
                    onClicked: page.alerts.toggle(sourceRow.modelData.id, !isAllowed)
                }
            }
        }
    }

    Copy {
        visible: page.managing && page.choices.length === 0
        text: search.text.trim() ? "No matching sources." : "No notification sources found."
    }

    Copy {
        visible: !page.managing && (page.alerts?.available ?? false) && page.entries.length === 0
        text: page.allowed.length ? "No alerts from your allowed sources." : "Choose the apps you want to hear from."
    }

    Repeater {
        model: page.managing ? [] : page.entries
        delegate: ColumnLayout {
            id: entryRow
            required property var modelData
            Layout.fillWidth: true
            spacing: 3
            Rectangle { Layout.fillWidth: true; height: 1; color: Design.color.subtleEdge }
            RowLayout {
                Layout.fillWidth: true
                Copy {
                    text: entryRow.modelData.time
                        ? entryRow.modelData.name + " · " + Qt.formatTime(entryRow.modelData.time, "HH:mm")
                        : entryRow.modelData.name
                    font.pixelSize: 12
                }
                JivaButton {
                    text: "Dismiss"
                    quiet: true
                    onClicked: page.alerts.dismiss(entryRow.modelData)
                }
            }
            Copy {
                visible: text.length > 0
                color: Design.color.text
                text: entryRow.modelData.title
            }
            Copy {
                visible: text.length > 0
                text: entryRow.modelData.message
            }
        }
    }
}
