import QtQuick
import QtQuick.Layouts
import "Design.js" as Design

Item {
    id: panel

    required property string title
    required property string key
    property string headingFont: ""
    property string auxiliary: ""
    property bool editing: false
    property int order: 0
    property int inset: 16
    property alias bodySpacing: body.spacing
    default property alias content: body.data
    readonly property bool inMotion: titleMove.active || resizeGrip.active
    signal activity()
    signal adjust(string key, point delta, bool resizing, bool finished)

    Rectangle {
        anchors.fill: parent
        radius: 21
        color: Design.color.panel
        border.color: panel.inMotion || panel.editing ? "#a0444d" : Design.color.edge
        antialiasing: true
    }

    // Consume taps on the plate so they do not also touch the wallpaper.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        onPressed: panel.activity()
        onPositionChanged: panel.activity()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.inset
        spacing: 8

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: panel.editing ? 25 : 18

            RowLayout {
                anchors.fill: parent
                spacing: 6
                Text {
                    text: panel.title
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: panel.headingFont
                    font.pixelSize: 10
                    font.letterSpacing: 1.55
                    color: Design.color.text
                }
                Text {
                    visible: panel.auxiliary.length > 0
                    text: panel.auxiliary
                    font.family: Design.bodyFont
                    font.pixelSize: 11
                    color: Design.color.secondary
                }
            }

            DragHandler {
                id: titleMove
                enabled: panel.editing
                target: null
                onActiveTranslationChanged: if (active)
                    panel.adjust(panel.key, activeTranslation, false, false)
                onActiveChanged: if (!active)
                    panel.adjust(panel.key, Qt.point(0, 0), false, true)
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6
            clip: true
        }
    }

    Item {
        width: 37
        height: 37
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: panel.editing

        Text {
            anchors.centerIn: parent
            text: "◢"
            color: Design.color.accent
            font.pixelSize: 13
        }

        DragHandler {
            id: resizeGrip
            enabled: panel.editing
            cursorShape: Qt.SizeFDiagCursor
            target: null
            onActiveTranslationChanged: if (active)
                panel.adjust(panel.key, activeTranslation, true, false)
            onActiveChanged: if (!active)
                panel.adjust(panel.key, Qt.point(0, 0), true, true)
        }
    }
}
