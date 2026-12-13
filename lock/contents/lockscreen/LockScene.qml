import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../shared" as Jiva
import "../shared/Design.js" as Design

FocusScope {
    id: scene
    required property bool showingPassword
    required property bool isSubmitting
    required property bool isAuthenticated
    required property bool canSubmit
    required property string userLabel
    required property string statusMessage
    required property var media
    property bool pinAvailable: false
    property bool pinMode: false
    readonly property bool validCredential: !pinMode || credential.acceptableInput
    property string artworkUrl: String(media?.artwork ?? "")
    property string previousLyric: ""
    property string currentLyric: ""
    property string nextLyric: ""
    property var highlightedLyric: null
    property date clock: new Date()
    readonly property bool playing: Boolean(media?.playing)
    readonly property bool coverVisible: playing && cover.status === Image.Ready
    property bool reducedMotion: false
    opacity: isAuthenticated ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: scene.reducedMotion ? 0 : 250; easing.type: Easing.InOutCubic } }

    signal unlockRequested()
    signal cancelRequested()
    signal credentialModeRequested()
    signal passwordSubmitted(string password)
    RegularExpressionValidator { id: pinDigits; regularExpression: /^[0-9]{6,12}$/ }

    function focusPassword() {
        if (showingPassword && !isSubmitting)
            credential.forceActiveFocus(Qt.OtherFocusReason);
    }

    function clearPassword() { credential.clear(); }
    function escapeLyric(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }


    function submitPassword() {
        if (!canSubmit || !validCredential)
            return;
        const password = credential.text;
        credential.clear();
        passwordSubmitted(password);
    }

    FontLoader { id: display; source: "../fonts/Michroma-Regular.ttf" }
    FontLoader { id: inter; source: "../fonts/Inter.ttf" }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: scene.clock = new Date() }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#161618" }
            GradientStop { position: 1; color: "#060607" }
        }
    }

    Jiva.Sculpture {
        anchors.centerIn: parent
        diameter: Math.min(scene.width * 0.43, scene.height * 0.56)
        width: diameter * 1.7
        height: diameter * 1.3
        opacity: scene.coverVisible ? 0 : scene.showingPassword ? 0.23 : 0.70
        visible: opacity > 0
        intensity: 0.62
        reducedMotion: scene.reducedMotion
        Behavior on opacity { NumberAnimation { duration: scene.reducedMotion ? 0 : 240 } }
    }

    Image {
        id: cover
        anchors.fill: parent
        source: /^file:\//.test(scene.artworkUrl) ? scene.artworkUrl : ""
        sourceSize: Qt.size(Math.min(2048, scene.width), Math.min(2048, scene.height))
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        opacity: scene.coverVisible ? (scene.showingPassword ? 0.28 : 1) : 0
        Behavior on opacity { NumberAnimation { duration: scene.reducedMotion ? 0 : 250 } }
    }

    Rectangle {
        anchors.fill: cover
        opacity: cover.opacity
        gradient: Gradient {
            GradientStop { position: 0; color: "#d609090b" }
            GradientStop { position: 0.46; color: "#3908090b" }
            GradientStop { position: 1; color: "#e6060608" }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !scene.showingPassword
        onClicked: scene.unlockRequested()
    }

    Text {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 32
        anchors.leftMargin: 38
        text: "JIVA"
        font.family: display.name
        font.pixelSize: 20
        font.letterSpacing: 5
        color: "#f0f0f3"
        Accessible.ignored: true
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(42, parent.height * 0.105)
        spacing: 9

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(scene.clock, "hh:mm")
            font.family: display.name
            font.pixelSize: Math.min(72, Math.max(38, scene.height * 0.096))
            color: "#f4f4f6"
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(scene.clock, "dddd, d MMMM")
            font.family: inter.name
            font.pixelSize: 14
            color: "#d1d1d6"
        }
    }

    Column {
        visible: scene.playing && !scene.showingPassword && scene.currentLyric.length > 0
        x: Math.max(26, scene.width * 0.13)
        width: scene.width - x * 2
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9

        Repeater {
            model: [scene.previousLyric, scene.currentLyric, scene.nextLyric]
            Text {
                required property int index
                required property string modelData
                width: parent.width
                wrapMode: Text.WordWrap
                readonly property var highlight: index === 1 ? scene.highlightedLyric : null
                text: highlight ? scene.escapeLyric(highlight[0]) +
                    '<font color="#ff8490">' + scene.escapeLyric(highlight[1]) + '</font>' +
                    '<font color="#bfc0c9">' + scene.escapeLyric(highlight[2]) + '</font>' : modelData
                textFormat: highlight ? Text.StyledText : Text.PlainText
                Accessible.name: modelData
                font.family: inter.name
                font.weight: index === 1 ? Font.Bold : Font.Medium
                font.pixelSize: index === 1 ? Math.min(68, scene.width / 17) : Math.min(28, scene.width / 37)
                color: index === 1 ? "#f5f5f7" : "#c2c2cc"
                opacity: index === 1 ? 1 : 0.63
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 38
        anchors.bottomMargin: 28
        width: Math.min(scene.width * 0.42, 400)
        visible: !scene.showingPassword && String(scene.media?.title ?? "").length > 0
        spacing: 7

        Text {
            Layout.fillWidth: true
            text: scene.media?.title ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: inter.name
            font.pixelSize: 17
            color: "#f5f5f7"
        }
        Text {
            Layout.fillWidth: true
            text: scene.media?.artist ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: inter.name
            font.pixelSize: 13
            color: "#c2c2ca"
        }
        RowLayout {
            Jiva.JivaButton { text: qsTr("Previous"); enabled: Boolean(scene.media?.canPrevious); onClicked: scene.media.previous() }
            Jiva.JivaButton { text: scene.playing ? qsTr("Pause") : qsTr("Play"); enabled: Boolean(scene.media?.canToggle); onClicked: scene.media.toggle() }
            Jiva.JivaButton { text: qsTr("Next"); enabled: Boolean(scene.media?.canNext); onClicked: scene.media.next() }
        }
    }

    Jiva.JivaButton {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 32
        text: qsTr("Unlock")
        visible: !scene.showingPassword
        onClicked: scene.unlockRequested()
    }

    Rectangle {
        id: entry
        anchors.centerIn: parent
        width: Math.min(426, scene.width - 42)
        height: form.implicitHeight + 52
        color: "#f119191b"
        border.color: scene.isSubmitting || scene.isAuthenticated ? Design.color.accent : Design.color.edge
        radius: 24
        opacity: scene.showingPassword ? 1 : 0
        scale: scene.showingPassword ? 1 : 0.985
        visible: opacity > 0
        enabled: scene.showingPassword
        Behavior on opacity { NumberAnimation { duration: scene.reducedMotion ? 0 : 180 } }
        Behavior on scale { NumberAnimation { duration: scene.reducedMotion ? 0 : 190; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: scene.reducedMotion ? 0 : 120 } }

        ColumnLayout {
            id: form
            anchors.fill: parent
            anchors.margins: 26
            spacing: 13

            Text {
                Layout.fillWidth: true
                text: scene.userLabel
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Design.color.text
                font.family: display.name
                font.pixelSize: 19
            }

            Controls.TextField {
                id: credential
                objectName: "jivaLockPassword"
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                enabled: !scene.isSubmitting && !scene.isAuthenticated
                selectByMouse: false
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                validator: scene.pinMode ? pinDigits : null
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                                  | (scene.pinMode ? Qt.ImhDigitsOnly : 0)
                placeholderText: scene.pinMode ? qsTr("Device PIN") : qsTr("Password")
                Accessible.name: placeholderText
                color: Design.color.text
                placeholderTextColor: Design.color.secondary
                font.family: inter.name
                font.pixelSize: 16
                onAccepted: scene.submitPassword()
                background: Rectangle {
                    radius: 10
                    color: Design.color.deep
                    border.color: credential.activeFocus ? Design.color.accent : Design.color.edge
                }
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: scene.isSubmitting ? qsTr("Checking…") : scene.statusMessage
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                color: scene.isSubmitting ? Design.color.secondary : "#faa2aa"
                font.family: inter.name
                font.pixelSize: 13
            }

            GridLayout {
                Layout.fillWidth: true
                visible: scene.pinMode
                columns: 3
                columnSpacing: 8
                rowSpacing: 6

                Repeater {
                    model: parent.visible ? ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "delete"] : []
                    delegate: Jiva.JivaButton {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        enabled: credential.enabled
                        text: modelData === "delete" ? "⌫" : modelData
                        Accessible.name: modelData === "delete" ? qsTr("Delete last digit") : modelData
                        onClicked: {
                            if (modelData === "delete") {
                                if (credential.length)
                                    credential.remove(credential.length - 1, credential.length);
                            } else if (credential.length < 12) {
                                credential.insert(credential.length, modelData);
                            }
                        }
                    }
                }
            }

            RowLayout {
                Jiva.JivaButton { text: qsTr("Unlock"); enabled: scene.canSubmit && scene.validCredential; onClicked: scene.submitPassword() }
                Jiva.JivaButton { text: qsTr("Back"); quiet: true; enabled: !scene.isSubmitting; onClicked: scene.cancelRequested() }
            }
            Jiva.JivaButton {
                objectName: "jivaLockSwitchCredential"
                visible: scene.pinAvailable
                enabled: !scene.isSubmitting && !scene.isAuthenticated
                quiet: true
                text: scene.pinMode ? qsTr("Use password") : qsTr("Use device PIN")
                onClicked: scene.credentialModeRequested()
            }
        }
    }
}
