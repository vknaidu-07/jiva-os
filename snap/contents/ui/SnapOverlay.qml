import QtQuick
import org.kde.kwin as KWin
import org.kde.plasma.core as PlasmaCore

PlasmaCore.Dialog {
    required property var controller
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.OnScreenDisplay
    backgroundHints: PlasmaCore.Dialog.NoBackground
    flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    outputOnly: true
    visible: true
    x: controller.workArea.x
    y: controller.workArea.y

    mainItem: Item {
        id: surface
        width: controller.workArea.width
        height: controller.workArea.height

        Rectangle {
            readonly property rect zone: controller.selected < 0 ? Qt.rect(0, 0, 0, 0) : controller.presets[controller.selected].zone
            visible: controller.selected >= 0
            x: Math.round(zone.x * surface.width) + 4
            y: Math.round(zone.y * surface.height) + 4
            width: Math.max(0, Math.round(zone.width * surface.width) - 8)
            height: Math.max(0, Math.round(zone.height * surface.height) - 8)
            radius: 16
            color: "#20f33542"
            border.color: "#dc4956"
            border.width: 2
        }

        Rectangle {
            id: thumbnail
            readonly property real aspect: controller.initialFrame ? controller.initialFrame.width / Math.max(1, controller.initialFrame.height) : 1.6
            width: Math.min(214, surface.width * 0.42)
            height: Math.max(76, Math.min(145, width / aspect + 16))
            x: Math.max(8, Math.min(surface.width - width - 8, controller.titlePoint.x - width / 2))
            y: Math.max(controller.trayY + controller.trayHeight + 8, Math.min(surface.height - height - 8, controller.titlePoint.y + 12))
            radius: 14
            color: "#eb19191c"
            border.color: "#d34551"
            KWin.WindowThumbnail {
                anchors.fill: parent
                anchors.margins: 8
                client: controller.moving
            }
        }

        Rectangle {
            id: tray
            x: controller.trayX
            y: controller.trayY
            width: controller.trayWidth
            height: controller.trayHeight
            radius: 18
            color: "#f519191c"
            border.color: "#4d4d54"

            Text {
                text: qsTr("Snap layouts")
                x: 14
                y: 9
                color: "#ececee"
                font.pixelSize: 13
            }

            Row {
                x: 12
                y: 31
                spacing: controller.spacing
                Repeater {
                    model: controller.presets
                    Rectangle {
                        id: card
                        required property int index
                        required property var modelData
                        readonly property bool highlighted: index === controller.selected
                        width: controller.cardWidth
                        height: 54
                        radius: 9
                        color: highlighted ? "#51262d" : "#29292d"
                        border.color: highlighted ? "#f33542" : "#4f4f56"

                        Rectangle {
                            id: diagram
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 7
                            width: 27
                            height: 19
                            color: "#121214"
                            radius: 3
                            Rectangle {
                                x: 2 + card.modelData.zone.x * (diagram.width - 4)
                                y: 2 + card.modelData.zone.y * (diagram.height - 4)
                                width: card.modelData.zone.width * (diagram.width - 4)
                                height: card.modelData.zone.height * (diagram.height - 4)
                                radius: 2
                                color: card.highlighted ? "#f33542" : "#9c626a"
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 32
                            text: card.modelData.label
                            color: "#e8e8ea"
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
