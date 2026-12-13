import QtQuick
import QtQml.Models
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

KWin.TabBoxSwitcher {
    id: switcher

    Instantiator {
        active: switcher.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            backgroundHints: PlasmaCore.Dialog.NoBackground
            flags: Qt.Popup | Qt.X11BypassWindowManagerHint
            visible: true
            x: Math.round(switcher.screenGeometry.x + (switcher.screenGeometry.width - surface.width) / 2)
            y: Math.round(switcher.screenGeometry.y + (switcher.screenGeometry.height - surface.height) / 2)

            onSceneGraphError: () => {}

            mainItem: FocusScope {
                id: surface
                readonly property int inset: 18
                readonly property int animationDuration: Math.min(140, Kirigami.Units.shortDuration)
                readonly property int availableWidth: Math.round(switcher.screenGeometry.width * 0.88)
                readonly property int tileWidth: Math.min(248, Math.max(148, Math.floor(availableWidth / 4)))
                readonly property int tileHeight: Math.round(tileWidth * 0.57) + 46
                width: ribbon.width + inset * 2
                height: tileHeight + 76
                focus: true

                function moveSelection(direction) {
                    if (ribbon.count > 0)
                        switcher.currentIndex = (switcher.currentIndex + direction + ribbon.count) % ribbon.count;
                }

                Keys.onLeftPressed: surface.moveSelection(-1)
                Keys.onRightPressed: surface.moveSelection(1)

                Rectangle {
                    anchors.fill: parent
                    radius: 24
                    color: "#f5171719"
                    border.color: "#48484f"
                }

                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: surface.inset
                    text: qsTr("Recent windows")
                    font.pixelSize: 16
                    font.weight: Font.Medium
                    color: "#efeff1"
                }

                ListView {
                    id: ribbon
                    anchors.left: parent.left
                    anchors.leftMargin: surface.inset
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: surface.inset
                    width: Math.min(Math.max(surface.tileWidth, (surface.tileWidth + spacing) * count - spacing),
                                    Math.max(surface.tileWidth, surface.availableWidth - surface.inset * 2))
                    height: surface.tileHeight
                    clip: true
                    orientation: ListView.Horizontal
                    spacing: 10
                    model: switcher.model
                    currentIndex: switcher.currentIndex
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: surface.animationDuration
                    focus: true

                    delegate: MouseArea {
                        id: tile
                        required property int index
                        required property string caption
                        required property var icon
                        required property var windowId
                        readonly property bool selected: ListView.isCurrentItem
                        width: surface.tileWidth
                        height: surface.tileHeight
                        hoverEnabled: true
                        Accessible.name: caption
                        Accessible.role: Accessible.ListItem
                        Accessible.selected: selected
                        onClicked: switcher.model.activate(index)

                        Rectangle {
                            anchors.fill: parent
                            radius: 15
                            color: tile.selected ? "#302025" : tile.containsMouse ? "#28282d" : "#202024"
                            border.color: tile.selected ? "#f33542" : "#414149"
                            Behavior on color { ColorAnimation { duration: surface.animationDuration } }
                            Behavior on border.color { ColorAnimation { duration: surface.animationDuration } }
                        }

                        Item {
                            id: preview
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 9
                            height: tile.height - 49
                            clip: true

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: tile.windowId
                            }
                        }

                        Kirigami.Icon {
                            id: appIcon
                            anchors.left: parent.left
                            anchors.leftMargin: 13
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            width: 22
                            height: 22
                            source: tile.icon
                        }

                        Text {
                            anchors.left: appIcon.right
                            anchors.right: parent.right
                            anchors.leftMargin: 8
                            anchors.rightMargin: 12
                            anchors.verticalCenter: appIcon.verticalCenter
                            text: tile.caption
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: tile.selected ? "#f5f3f4" : "#c9c8ce"
                            font.pixelSize: 13
                        }
                    }
                }

                Text {
                    anchors.centerIn: ribbon
                    visible: ribbon.count === 0
                    text: qsTr("No open windows")
                    color: "#a3a3aa"
                    font.pixelSize: 13
                }

                NumberAnimation on opacity {
                    from: 0
                    to: 1
                    duration: surface.animationDuration
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
