import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design

ColumnLayout {
    id: page
    objectName: "jivaMusicPage"
    required property var home
    readonly property var media: home.media
    readonly property var audio: home.audio
    spacing: 16

    RowLayout {
        spacing: 14
        Layout.fillWidth: true

        Image {
            Layout.preferredWidth: 72
            Layout.preferredHeight: 72
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            source: page.media?.artwork ?? ""
            visible: status === Image.Ready && page.width >= 405
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                Layout.fillWidth: true
                text: page.media?.title || "Nothing playing"
                textFormat: Text.PlainText
                color: Design.color.text
                font.family: Design.bodyFont
                font.pixelSize: 25
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: page.media?.artist || ""
                textFormat: Text.PlainText
                color: Design.color.secondary
                font.family: Design.bodyFont
                font.pixelSize: 14
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 158
        radius: 14
        color: Design.color.deep
        border.color: Design.color.subtleEdge
        Accessible.role: Accessible.Chart
        Accessible.name: "Playback frequency spectrum"

        Row {
            id: bars
            anchors.fill: parent
            anchors.margins: 16
            spacing: 5
            Repeater {
                model: 18
                Rectangle {
                    required property int index
                    readonly property real level: page.audio?.bands[index] ?? 0
                    anchors.bottom: bars.bottom
                    width: Math.max(2, (bars.width - 17 * bars.spacing) / 18)
                    height: Math.max(3, bars.height * level)
                    radius: 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: Design.color.accent }
                        GradientStop { position: 1; color: Design.color.accentSoft }
                    }
                    Behavior on height {
                        enabled: !page.home.reducedMotion
                        NumberAnimation { duration: 86; easing.type: Easing.OutCubic }
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            width: parent.width - 32
            visible: !page.audio?.ready
            text: !page.home.audioEnabled ? "Visualizer is off"
                : page.home.reducedMotion ? "Reduced motion is on"
                : !page.media?.playing ? "Play music to see the spectrum"
                : "Waiting for playback audio"
            color: Design.color.secondary
            font.family: Design.bodyFont
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8

        JivaButton {
            visible: page.media?.canPrevious ?? false
            text: "Previous"
            onClicked: page.media.previous()
        }
        JivaButton {
            visible: page.media?.canToggle ?? false
            text: page.media?.playing ? "Pause" : "Play"
            primary: true
            onClicked: page.media.toggle()
        }
        JivaButton {
            visible: page.media?.canNext ?? false
            text: "Next"
            onClicked: page.media.next()
        }
        JivaButton {
            text: "Open Spotify"
            quiet: true
            onClicked: Qt.openUrlExternally("https://open.spotify.com/")
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "React to playback audio"
            color: Design.color.text
            font.family: Design.bodyFont
            font.pixelSize: 13
            wrapMode: Text.WordWrap
        }
        Controls.Switch {
            objectName: "jivaAudioVisualizerSwitch"
            Accessible.name: "React to playback audio"
            checked: page.home.audioEnabled
            onToggled: page.home.configuration.audioVisualizer = checked
        }
    }

    Loader {
        Layout.fillWidth: true
        active: Boolean(page.home.supportsOnlineLyrics)
        source: "KdeLyricsSettings.qml"
    }
}
