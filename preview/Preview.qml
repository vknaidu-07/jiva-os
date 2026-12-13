import QtQuick
import QtCore
import "../plasma/contents/ui" as Jiva

Jiva.HomeSurface {
    width: 1440
    height: 900
    configuration: localSettings

    Settings {
        id: localSettings
        category: "Home"
        property int panelTimeout: 15
        property bool keepPanelsVisible: false
        property bool reducedMotion: false
        property bool audioVisualizer: true
        property int particleIntensity: 85
        property string panelLayout: "{}"
        property string workspaceLayouts: "{}"
        property string taskData: "[]"
        property string projectData: "[]"
        property string weatherLocation: "{}"
        property string financeSymbols: "[]"
        property string alertSources: "[]"
        property bool alertSound: true
        property string launcherCategories: ""
        property string launcherAssignments: "{}"
    }
}
