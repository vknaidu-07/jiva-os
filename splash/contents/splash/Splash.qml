import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: splash
    color: "#0b0b0c"

    // KSplash sets the stage as Plasma starts and closes at stage six.
    property int stage: 0
    readonly property bool animate: Kirigami.Units.longDuration > 1
    readonly property real scaleUnit: Math.min(width, height)

    FontLoader { id: wordmark; source: "Michroma-Regular.ttf" }

    Item {
        anchors.fill: parent
        opacity: splash.stage < 5 ? 1 : 0
        Behavior on opacity {
            enabled: splash.animate
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Sculpture {
            id: sculpture
            anchors.centerIn: parent
            width: diameter * 1.4
            height: diameter * 1.4
            diameter: Math.min(350, splash.scaleUnit * 0.47)
            reducedMotion: true
            scale: splash.animate && splash.stage < 2 ? 0.92 : 1
            Behavior on scale {
                NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: sculpture.top
            anchors.bottomMargin: 4
            color: "#f2edeb"
            text: "JIVA"
            font.family: wordmark.name
            font.pixelSize: Math.max(14, Math.min(24, splash.scaleUnit * 0.032))
            font.letterSpacing: 6
        }

        Rectangle {
            anchors.top: sculpture.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(112, splash.scaleUnit * 0.24)
            height: 2
            radius: 1
            color: "#363639"

            Rectangle {
                width: parent.width * Math.min(1, Math.max(0, splash.stage / 5))
                height: parent.height
                radius: parent.radius
                color: "#f24652"
                Behavior on width {
                    enabled: splash.animate
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
