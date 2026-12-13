import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../local.jiva.desktop/contents/ui" as Jiva

PlasmoidItem {
    id: dock
    preferredRepresentation: fullRepresentation
    activationTogglesExpanded: false
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: qsTr("Jiva Apps")
    toolTipSubText: qsTr("Open the app launcher")
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: qsTr("Quick controls")
            icon.name: "preferences-system"
            onTriggered: Jiva.JivaSession.controlsRequested(Plasmoid.containment.screen)
        }
    ]

    function openLauncher() {
        Jiva.JivaSession.launcherRequested(Plasmoid.containment.screen);
    }

    Connections {
        target: Plasmoid
        function onActivated() { dock.openLauncher(); }
    }

    fullRepresentation: Controls.AbstractButton {
        id: button
        text: qsTr("Jiva Apps")
        Layout.preferredWidth: 58
        Layout.minimumWidth: 44
        Layout.minimumHeight: 40
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        onClicked: dock.openLauncher()

        background: Rectangle {
            anchors.centerIn: parent
            width: Math.min(42, parent.width - 4)
            height: Math.min(42, parent.height - 4)
            radius: 12
            color: button.down ? "#431b21" : button.hovered ? "#29292e" : "#17171b"
            border.color: button.visualFocus ? "#f33542" : "#535359"
        }

        contentItem: Item {
            Item {
                width: 22
                height: 22
                anchors.centerIn: parent

                Rectangle { x: 3; y: 3; width: 16; height: 2; radius: 1; color: "#ececef" }
                Rectangle { x: 15; y: 4; width: 3; height: 12; radius: 1; color: "#ececef" }
                Rectangle { x: 7; y: 14; width: 11; height: 3; radius: 1; color: "#ececef" }
                Rectangle { x: 3; y: 18; width: 3; height: 3; radius: 1.5; color: "#f33542" }
            }
        }
    }
}
