import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import org.kde.plasma.workspace.dbus as DBus
import "Design.js" as Design

ColumnLayout {
    id: settings
    property string savedContact: ""
    property bool ready: false
    property bool saving: false
    property string feedback: ""
    spacing: 8

    function call(method, signature, args, success, failure) {
        DBus.SessionBus.asyncCall({
            service: "org.jiva.Lyrics1", path: "/Lyrics", iface: "org.jiva.Lyrics1",
            member: method, signature: signature, arguments: args
        }, success, failure);
    }

    function save(value) {
        saving = true;
        feedback = "";
        call("SetContact", "(s)", [value], reply => {
            saving = false;
            if (reply.value !== true) {
                feedback = qsTr("Enter a public HTTPS project URL or support email.");
                return;
            }
            savedContact = value;
            contact.text = value;
        }, () => {
            saving = false;
            feedback = qsTr("Couldn’t save the lyric setting.");
        });
    }

    Component.onCompleted: call("GetContact", "()", [], reply => {
        savedContact = String(reply.value ?? "");
        contact.text = savedContact;
        ready = true;
    }, () => { feedback = qsTr("Lyric settings are unavailable."); })

    Text {
        Layout.fillWidth: true
        text: qsTr("Online lyrics on the lock screen")
        color: Design.color.text
        font.family: Design.bodyFont
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }

    Text {
        Layout.fillWidth: true
        text: qsTr("LRCLIB checks the playing track’s title, artist, album, and duration while Jiva is locked. LRCLIB requires a project URL or support email to identify the app.")
        wrapMode: Text.WordWrap
        color: Design.color.secondary
        font.family: Design.bodyFont
        font.pixelSize: 13
    }

    Controls.TextField {
        id: contact
        objectName: "jivaLyricsContact"
        Layout.fillWidth: true
        enabled: settings.ready && !settings.saving
        placeholderText: qsTr("Public project URL or support email")
        Accessible.name: placeholderText
        maximumLength: 220
        font.family: Design.bodyFont
        color: Design.color.text
        placeholderTextColor: Design.color.secondary
        background: Rectangle {
            radius: 8
            color: Design.color.deep
            border.color: contact.activeFocus ? Design.color.accent : Design.color.edge
        }
        onAccepted: if (saveButton.enabled) settings.save(text.trim());
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8
        JivaButton {
            id: saveButton
            objectName: "jivaEnableOnlineLyrics"
            text: settings.savedContact ? qsTr("Update contact") : qsTr("Enable lookup")
            primary: true
            enabled: settings.ready && !settings.saving && contact.text.trim() !== "" && contact.text.trim() !== settings.savedContact
            onClicked: settings.save(contact.text.trim())
        }
        JivaButton {
            objectName: "jivaDisableOnlineLyrics"
            text: qsTr("Disable lookup")
            visible: settings.savedContact !== ""
            enabled: !settings.saving
            onClicked: settings.save("")
        }
    }

    Text {
        Layout.fillWidth: true
        visible: text.length > 0
        text: settings.feedback
        wrapMode: Text.WordWrap
        color: Design.color.accentSoft
        font.family: Design.bodyFont
        font.pixelSize: 13
    }
}
