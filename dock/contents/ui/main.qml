pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQml.Models
import QtQuick.Controls.Basic as Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager
import "../../../local.jiva.desktop/contents/ui" as Jiva

PlasmoidItem {
    id: dock

    readonly property bool showTaskbar: Plasmoid.configuration.showTaskbar
    readonly property int motionDuration: Math.min(155, Kirigami.Units.shortDuration)
    readonly property int cellSize: 48
    readonly property int minimumRailWidth: 2 * cellSize
    readonly property int expectedRailWidth: Math.min(tasks.count * cellSize,
        Math.max(minimumRailWidth, Plasmoid.containment.screenGeometry.width - 236))
    readonly property int controlsWidth: 2 * cellSize + 20

    preferredRepresentation: fullRepresentation
    activationTogglesExpanded: false
    Layout.minimumWidth: showTaskbar ? cellSize + controlsWidth + 16 + Math.min(expectedRailWidth, minimumRailWidth) : cellSize
    Layout.preferredWidth: showTaskbar ? cellSize + controlsWidth + 16 + expectedRailWidth : cellSize
    Layout.minimumHeight: cellSize
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: qsTr("Jiva Taskbar")
    toolTipSubText: qsTr("Apps and workspaces")

    function openLauncher() {
        Jiva.JivaSession.launcherRequested(Plasmoid.containment.screen);
    }

    function openOverview() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel",
            path: "/component/kwin",
            iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut",
            signature: "(s)",
            arguments: ["Overview"]
        });
    }

    function openControls() {
        Jiva.JivaSession.controlsRequested(Plasmoid.containment.screen);
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: qsTr("Overview")
            icon.name: "view-grid-symbolic"
            onTriggered: dock.openOverview()
        },
        PlasmaCore.Action {
            text: qsTr("Quick controls")
            icon.name: "preferences-system"
            onTriggered: dock.openControls()
        }
    ]

    Connections {
        target: Plasmoid
        function onActivated() { dock.openLauncher(); }
    }

    TaskManager.ActivityInfo { id: activityInfo }

    TaskManager.TasksModel {
        id: tasks

        activity: activityInfo.currentActivity
        filterByActivity: true
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        hideActivatedLaunchers: true
        launchInPlace: true
        taskReorderingEnabled: true

        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
    }

    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged() {
            const saved = Plasmoid.configuration.launchers;
            if (Array.from(tasks.launcherList).join("\n") !== Array.from(saved).join("\n"))
                tasks.launcherList = saved;
        }
    }

    fullRepresentation: Item {
        id: surface

        HoverHandler { id: surfaceHover }

        Rectangle {
            anchors.fill: parent
            visible: dock.showTaskbar
            opacity: surfaceHover.hovered ? 1 : 0.94
            radius: 15
            border.color: "#55565d"
            gradient: Gradient {
                GradientStop { position: 0; color: "#f02b2c30" }
                GradientStop { position: 0.22; color: "#ee17181c" }
                GradientStop { position: 1; color: "#f0101114" }
            }
            Behavior on opacity { NumberAnimation { duration: dock.motionDuration } }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: dock.showTaskbar ? 8 : 0
            anchors.rightMargin: dock.showTaskbar ? 8 : 0
            spacing: 4

            DockButton {
                text: qsTr("Jiva Apps")
                motionDuration: dock.motionDuration
                Layout.preferredWidth: dock.cellSize
                Layout.fillHeight: true
                onClicked: dock.openLauncher()

                artwork: Item {
                    Item {
                        width: 22
                        height: 22
                        anchors.centerIn: parent
                        Rectangle { x: 3; y: 3; width: 16; height: 2; radius: 1; color: "#ececef" }
                        Rectangle { x: 15; y: 4; width: 3; height: 12; radius: 1; color: "#ececef" }
                        Rectangle { x: 7; y: 14; width: 11; height: 3; radius: 1; color: "#ececef" }
                        Rectangle { x: 3; y: 18; width: 3; height: 3; radius: 1.5; color: "#ff4453" }
                    }
                }
            }

            ListView {
                id: rail

                visible: dock.showTaskbar
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: dock.expectedRailWidth
                model: visible ? tasks : null
                orientation: ListView.Horizontal
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                keyNavigationEnabled: false
                onContentXChanged: publishTimer.restart()
                onCountChanged: publishTimer.restart()
                onWidthChanged: publishTimer.restart()

                add: Transition {
                    NumberAnimation {
                        property: "opacity"; from: 0; to: 1
                        duration: dock.motionDuration
                    }
                }
                displaced: Transition {
                    NumberAnimation {
                        property: "x"; duration: dock.motionDuration
                        easing.type: Easing.OutCubic
                    }
                }

                delegate: DockButton {
                    id: task

                    required property int index
                    required property var model
                    readonly property var taskIndex: tasks.makeModelIndex(index)
                    readonly property url launcherUrl: model.LauncherUrlWithoutIcon
                    readonly property bool pinned: Boolean(model.IsLauncher || model.HasLauncher)

                    width: dock.cellSize
                    height: rail.height
                    text: model.AppName || model.display
                    motionDuration: dock.motionDuration
                    running: Boolean(model.IsWindow || model.IsGroupParent)
                    current: Boolean(model.IsActive)
                    attention: Boolean(model.IsDemandingAttention)
                    minimized: running && Boolean(model.IsMinimized)

                    function publishGeometry() {
                        if (!running || x + width <= rail.contentX || x >= rail.contentX + rail.width)
                            return;
                        const global = mapToGlobal(0, 0);
                        const screen = Plasmoid.containment.screenGeometry;
                        const y = screen.height > 0 && Plasmoid.location === PlasmaCore.Types.BottomEdge
                            ? Math.min(global.y, screen.y + screen.height - height - 8)
                            : global.y;
                        tasks.requestPublishDelegateGeometry(taskIndex, Qt.rect(global.x, y, width, height), task);
                    }

                    onRunningChanged: publishTimer.restart()
                    onIndexChanged: publishTimer.restart()
                    Component.onCompleted: publishTimer.restart()
                    onClicked: {
                        if (model.IsGroupParent) {
                            windowMenu.popup(task, 0, -windowMenu.implicitHeight - 4);
                        } else if (model.IsActive && model.IsMinimizable && !model.IsMinimized) {
                            publishGeometry();
                            tasks.requestToggleMinimized(taskIndex);
                        } else {
                            tasks.requestActivate(taskIndex);
                        }
                    }
                    onPressAndHold: optionsMenu.popup(task, 0, -optionsMenu.implicitHeight - 4)

                    artwork: Kirigami.Icon {
                        source: task.model.decoration || "application-x-executable"
                        active: false
                    }

                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: task.optionsMenu.popup(task, 0, -task.optionsMenu.implicitHeight - 4)
                    }

                    property Controls.Menu optionsMenu: Controls.Menu {
                        popupType: Controls.Popup.Window
                        Controls.MenuItem {
                            text: task.pinned ? qsTr("Unpin from taskbar") : qsTr("Pin to taskbar")
                            enabled: String(task.launcherUrl).length > 0
                            onTriggered: {
                                if (task.pinned)
                                    tasks.requestRemoveLauncher(task.launcherUrl);
                                else
                                    tasks.requestAddLauncher(task.launcherUrl);
                            }
                        }
                        Controls.MenuItem {
                            text: qsTr("Open new window")
                            enabled: Boolean(task.model.IsLauncher || task.model.CanLaunchNewInstance)
                            onTriggered: {
                                if (task.model.IsLauncher)
                                    tasks.requestActivate(task.taskIndex);
                                else
                                    tasks.requestNewInstance(task.taskIndex);
                            }
                        }
                        Controls.MenuItem {
                            text: qsTr("Move left")
                            enabled: task.index > 0
                            onTriggered: {
                                if (tasks.move(task.index, task.index - 1))
                                    tasks.syncLaunchers();
                            }
                        }
                        Controls.MenuItem {
                            text: qsTr("Move right")
                            enabled: task.index + 1 < tasks.count
                            onTriggered: {
                                if (tasks.move(task.index, task.index + 1))
                                    tasks.syncLaunchers();
                            }
                        }
                        Controls.MenuItem {
                            text: qsTr("Close window")
                            enabled: !task.model.IsGroupParent && Boolean(task.model.IsClosable)
                            onTriggered: tasks.requestClose(task.taskIndex)
                        }
                    }

                    property Controls.Menu windowMenu: Controls.Menu {
                        id: windowMenu
                        popupType: Controls.Popup.Window
                        width: 260

                        Instantiator {
                            active: windowMenu.visible && Boolean(task.model.IsGroupParent)
                            model: DelegateModel {
                                model: tasks
                                rootIndex: task.taskIndex
                                delegate: Controls.MenuItem {
                                    required property int index
                                    required property var model
                                    text: model.display
                                    onTriggered: tasks.requestActivate(tasks.makeModelIndex(task.index, index))
                                }
                            }
                            onObjectAdded: (index, item) => windowMenu.insertItem(index, item)
                            onObjectRemoved: (index, item) => windowMenu.removeItem(item)
                        }
                    }
                }
            }

            Rectangle {
                visible: dock.showTaskbar
                Layout.preferredWidth: 1
                Layout.preferredHeight: 24
                color: "#393a40"
            }

            DockButton {
                visible: dock.showTaskbar
                Layout.preferredWidth: dock.cellSize
                Layout.fillHeight: true
                motionDuration: dock.motionDuration
                text: qsTr("Overview")
                onClicked: dock.openOverview()

                artwork: Item {
                    Grid {
                        anchors.centerIn: parent
                        columns: 2
                        spacing: 3
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                width: 7; height: 7; radius: 1.5; color: "#c3c4cc"
                            }
                        }
                    }
                }
            }

            DockButton {
                visible: dock.showTaskbar
                Layout.preferredWidth: dock.cellSize
                Layout.fillHeight: true
                motionDuration: dock.motionDuration
                text: qsTr("Quick controls")
                onClicked: dock.openControls()

                artwork: Item {
                    Item {
                        width: 22
                        height: 20
                        anchors.centerIn: parent
                        Rectangle { x: 1; y: 5; width: 20; height: 2; radius: 1; color: "#c3c4cc" }
                        Rectangle { x: 1; y: 13; width: 20; height: 2; radius: 1; color: "#c3c4cc" }
                        Rectangle { x: 13; y: 3; width: 5; height: 6; radius: 1; color: "#c3c4cc" }
                        Rectangle { x: 5; y: 11; width: 5; height: 6; radius: 1; color: "#c3c4cc" }
                    }
                }
            }
        }

        Timer {
            id: publishTimer
            interval: 250
            onTriggered: {
                for (const item of rail.contentItem.children)
                    item.publishGeometry?.();
            }
        }
    }
}
