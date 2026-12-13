import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import "PinSupport.js" as PinSupport

FocusScope {
    id: greeter
    focus: true
    property var backend: sddm
    property var accounts: userModel
    property var sessions: sessionModel
    property bool submitting: false
    property bool authenticated: false
    property string message: ""
    property bool pinMode: false
    readonly property bool validCredential: !pinMode || password.acceptableInput
    property date now: new Date()
    RegularExpressionValidator { id: pinDigits; regularExpression: /^[0-9]{6,12}$/ }

    function submit() {
        const user = username.text.trim();
        if (submitting || authenticated || !user || desktopSession.currentIndex < 0 || !validCredential)
            return;
        message = "";
        submitting = true;
        const secret = pinMode ? PinSupport.encode(password.text) : password.text;
        password.clear();
        backend.login(user, secret, desktopSession.currentIndex);
    }

    Connections {
        target: greeter.backend
        function onLoginFailed() {
            greeter.submitting = false;
            greeter.message = greeter.pinMode ? qsTr("Device PIN unavailable or incorrect. You can use your password.")
                                              : qsTr("Sign-in failed. Check your username and password.");
            password.forceActiveFocus();
        }
        function onLoginSucceeded() {
            greeter.authenticated = true;
            if (keyboard.visible)
                Qt.inputMethod.hide();
        }
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: greeter.now = new Date() }
    FontLoader { id: wordmark; source: "Michroma-Regular.ttf" }

    Rectangle { anchors.fill: parent; color: "#0b0b0c" }
    Image {
        anchors.fill: parent
        source: "wallpaper.png"
        fillMode: Image.PreserveAspectCrop
        smooth: true
        opacity: 0.6
    }

    Flickable {
        anchors.fill: parent
        anchors.bottomMargin: keyboard.item?.visible ? keyboard.item.height : 0
        contentWidth: width
        contentHeight: Math.max(height, signIn.implicitHeight + 48)
        clip: true
        opacity: greeter.authenticated ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 220 } }

        ColumnLayout {
            id: signIn
            anchors.centerIn: parent
            width: Math.min(430, greeter.width - 40)
            spacing: keyboard.visible ? 12 : 17

            Text {
                Layout.alignment: Qt.AlignHCenter
                font.family: wordmark.name
                font.pixelSize: 18
                font.letterSpacing: 5
                text: "JIVA"
                color: "#f2edeb"
                visible: !keyboard.visible
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                font.family: wordmark.name
                font.pixelSize: Math.min(54, greeter.width * 0.11)
                text: Qt.formatTime(greeter.now, "HH:mm")
                color: "#f2edeb"
                visible: !keyboard.visible
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: form.implicitHeight + 36
                Rectangle { anchors.fill: parent; radius: 21; color: "#ee171719"; border.color: "#454548" }

                ColumnLayout {
                    id: form
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 18
                    spacing: 12

                    Entry {
                        id: username
                        objectName: "jivaGreeterUsername"
                        text: greeter.accounts?.lastUser ?? ""
                        placeholderText: qsTr("Username")
                        Accessible.name: placeholderText
                        onAccepted: password.forceActiveFocus()
                    }
                    Entry {
                        id: password
                        objectName: "jivaGreeterPassword"
                        placeholderText: greeter.pinMode ? qsTr("Device PIN") : qsTr("Password")
                        Accessible.name: placeholderText
                        echoMode: TextInput.Password
                        passwordMaskDelay: 0
                        validator: greeter.pinMode ? pinDigits : null
                        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                          | (greeter.pinMode ? Qt.ImhDigitsOnly : 0)
                        onAccepted: greeter.submit()
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: greeter.message
                        textFormat: Text.PlainText
                        wrapMode: Text.WordWrap
                        color: "#ff7780"
                    }
                    Controls.ComboBox {
                        id: desktopSession
                        Layout.fillWidth: true
                        model: greeter.sessions
                        textRole: "name"
                        currentIndex: count ? Math.max(0, Math.min(count - 1, greeter.sessions?.lastIndex ?? 0)) : -1
                        visible: count > 1
                        implicitHeight: 46
                        Accessible.name: qsTr("Desktop session")
                        palette.text: "#f2edeb"
                        palette.buttonText: "#f2edeb"
                        palette.base: "#19191b"
                        palette.button: "#242427"
                        palette.highlight: "#872732"
                    }
                    Action {
                        Layout.fillWidth: true
                        text: greeter.submitting ? qsTr("Signing in…") : qsTr("Sign in")
                        highlighted: true
                        enabled: username.text.trim().length > 0 && desktopSession.currentIndex >= 0 && greeter.validCredential
                                 && !greeter.submitting && !greeter.authenticated
                        onClicked: greeter.submit()
                    }
                    Action {
                        objectName: "jivaGreeterSwitchCredential"
                        Layout.fillWidth: true
                        visible: PinSupport.available
                        enabled: !greeter.submitting && !greeter.authenticated
                        text: greeter.pinMode ? qsTr("Use password") : qsTr("Use device PIN")
                        onClicked: {
                            password.clear();
                            greeter.pinMode = !greeter.pinMode;
                            greeter.message = "";
                            password.forceActiveFocus();
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                Action {
                    objectName: "jivaGreeterKeyboard"
                    text: keyboard.visible ? qsTr("Hide keyboard") : qsTr("Keyboard")
                    visible: keyboard.status === Loader.Ready
                    onClicked: {
                        if (keyboard.visible) {
                            Qt.inputMethod.hide();
                            return;
                        }
                        (username.text ? password : username).forceActiveFocus();
                        Qt.callLater(keyboard.item.open);
                    }
                }
                Action { text: qsTr("Restart"); visible: !keyboard.visible && Boolean(greeter.backend?.canReboot); onClicked: greeter.backend.reboot() }
                Action { text: qsTr("Shut down"); visible: !keyboard.visible && Boolean(greeter.backend?.canPowerOff); onClicked: greeter.backend.powerOff() }
            }
        }
    }

    Loader {
        id: keyboard
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        source: "VirtualKeys.qml"
        visible: item?.active ?? false
    }

    Component.onCompleted: (username.text ? password : username).forceActiveFocus()

    component Entry: Controls.TextField {
        Layout.fillWidth: true
        implicitHeight: 46
        color: "#f2edeb"
        placeholderTextColor: "#aaa9ad"
        selectByMouse: true
        background: Rectangle {
            radius: 11
            color: "#111113"
            border.color: parent.activeFocus ? "#eb515d" : "#454548"
        }
    }

    component Action: Controls.Button {
        implicitHeight: 46
        palette.buttonText: "#f2edeb"
        background: Rectangle {
            radius: 11
            color: !parent.enabled ? "#232326" : parent.highlighted ? (parent.down ? "#a13945" : "#7c2833") : "#27272a"
            border.color: parent.activeFocus ? "#ee6771" : "#454548"
        }
    }
}
