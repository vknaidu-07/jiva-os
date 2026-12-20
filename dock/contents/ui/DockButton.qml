import QtQuick
import QtQuick.Controls.Basic as Controls

Controls.AbstractButton {
    id: button

    required property int motionDuration
    property bool running: false
    property bool current: false
    property bool attention: false
    property bool minimized: false
    property bool lifted: hovered || visualFocus
    property Component artwork

    implicitWidth: 48
    implicitHeight: 48
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Controls.ToolTip.text: text
    Controls.ToolTip.delay: 620
    Controls.ToolTip.visible: hovered && !down

    onPressed: {
        if (motionDuration > 0)
            pressPulse.restart();
    }
    onMinimizedChanged: {
        if (minimized && motionDuration > 0)
            pressPulse.restart();
    }

    background: Item {
        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 11
            color: button.down ? "#342126" : button.lifted ? "#292a2e" : "#202125"
            border.color: button.visualFocus ? "#a0a1a7" : "#37383e"
            opacity: button.down || button.lifted ? 1 : button.current ? 0.58 : 0

            Behavior on opacity { NumberAnimation { duration: button.motionDuration } }
            Behavior on color { ColorAnimation { duration: button.motionDuration } }
        }

        Rectangle {
            id: pulse
            anchors.centerIn: parent
            width: parent.width - 8
            height: parent.height - 8
            radius: 11
            color: "transparent"
            border.color: "#ff4b59"
            opacity: 0
            scale: 1
        }

        ParallelAnimation {
            id: pressPulse
            NumberAnimation {
                target: pulse; property: "opacity"; from: 0.55; to: 0
                duration: button.motionDuration * 2
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: pulse; property: "scale"; from: 0.78; to: 1
                duration: button.motionDuration * 2
                easing.type: Easing.OutCubic
            }
        }
    }

    contentItem: Item {
        Loader {
            width: 30
            height: 30
            sourceComponent: button.artwork
            anchors.centerIn: parent
            anchors.verticalCenterOffset: button.lifted ? -4 : -1
            scale: button.down ? 0.92 : button.lifted ? 1.08 : 1

            Behavior on anchors.verticalCenterOffset {
                NumberAnimation { duration: button.motionDuration; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: button.motionDuration; easing.type: Easing.OutCubic }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            width: button.current ? 23 : 4
            height: button.current ? 2 : 4
            radius: 2
            color: button.current || button.attention ? "#ff4453" : "#8f9199"
            opacity: button.running || button.attention ? 1 : 0

            Behavior on width {
                NumberAnimation { duration: button.motionDuration; easing.type: Easing.OutCubic }
            }
            Behavior on color { ColorAnimation { duration: button.motionDuration } }
            Behavior on opacity { NumberAnimation { duration: button.motionDuration } }
        }
    }
}
