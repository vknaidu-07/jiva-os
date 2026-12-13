import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import "Design.js" as Design

ColumnLayout {
    id: page
    required property var gmail
    readonly property var account: gmail?.state ?? ({})
    readonly property bool waiting: Boolean(gmail?.pending || account.busy)
    readonly property string gmailUrl: "https://mail.google.com/mail/" + (account.email ? "?authuser=" + encodeURIComponent(account.email) : "")
    spacing: 10

    FileDialog {
        id: clientPicker
        title: "Select your Google desktop OAuth file"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Google OAuth files (*.json)"]
        onAccepted: page.gmail.invoke("ImportClient", selectedFile.toString())
    }

    component Label: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Design.color.secondary
        font.family: Design.bodyFont
        font.pixelSize: 13
        lineHeight: 1.2
    }

    Label {
        text: page.account.email ?? ""
        visible: text.length > 0
        color: Design.color.text
        font.pixelSize: 15
    }
    Label {
        visible: !page.account.connected
        text: "Connect Gmail to see the unread count, senders, and subjects. Open a message in Gmail to read it."
    }
    Label {
        visible: !page.account.client && !page.account.connected
        text: "Enable the Gmail API in the Google Cloud project for your desktop OAuth file."
    }
    Label {
        visible: page.account.connected && !page.account.reconnect && Number.isInteger(page.account.unread)
        text: page.account.unread === 1 ? "1 unread message" : page.account.unread + " unread messages"
    }
    Label {
        text: page.account.error || ({ importing: "Checking OAuth settings…", signingIn: "Approve Gmail access in your browser…",
            refreshing: "Checking your inbox…", disconnecting: "Disconnecting Gmail…" }[page.account.busy] ?? "")
        visible: text.length > 0
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6

        JivaButton {
            objectName: "jivaGmailImport"
            text: page.account.client ? "Change OAuth file" : "Import Google OAuth file"
            visible: Boolean(page.gmail) && !page.account.connected
            enabled: !page.waiting
            onClicked: clientPicker.open()
        }
        JivaButton {
            text: "Use watchlist OAuth file"
            visible: Boolean(page.gmail) && !page.account.client && !page.account.connected
            enabled: !page.waiting
            onClicked: page.gmail.invoke("UseWatchlistClient")
        }
        JivaButton {
            objectName: "jivaGmailConnect"
            text: "Connect Gmail"
            primary: true
            visible: Boolean(page.account.client) && !page.account.connected
            enabled: !page.waiting
            onClicked: page.gmail.invoke("Connect", true)
        }
        JivaButton {
            text: "Connect for this session"
            visible: Boolean(page.account.client) && !page.account.connected
            enabled: !page.waiting
            onClicked: page.gmail.invoke("Connect", false)
        }
        JivaButton {
            text: "Cancel sign-in"
            visible: page.account.busy === "signingIn"
            onClicked: page.gmail.invoke("Cancel")
        }
        JivaButton {
            text: "Refresh inbox"
            visible: Boolean(page.account.connected) && !page.account.reconnect
            enabled: !page.waiting
            onClicked: page.gmail.refresh(true)
        }
        JivaButton {
            text: "Open Gmail"
            quiet: true
            onClicked: Qt.openUrlExternally(page.gmailUrl + "#inbox")
        }
        JivaButton {
            text: "Disconnect"
            visible: Boolean(page.account.connected)
            enabled: !page.waiting
            quiet: true
            onClicked: page.gmail.invoke("Disconnect")
        }
    }
    Label {
        visible: Boolean(page.account.client) && !page.account.connected
        text: "Connect Gmail saves authorization in your Linux wallet. Session access ends when you log out."
    }
    Label {
        visible: Array.isArray(page.account.messages) && !page.account.messages.length && !page.waiting
        text: "The inbox is empty."
    }
    Repeater {
        model: page.account.messages ?? []
        delegate: ColumnLayout {
            id: entry
            required property var modelData
            Layout.fillWidth: true
            spacing: 3
            Rectangle { Layout.fillWidth: true; height: 1; color: Design.color.subtleEdge }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 5
                Label {
                    text: entry.modelData.subject
                    color: Design.color.text
                    font.bold: entry.modelData.unread
                }
                JivaButton {
                    text: "Open"
                    quiet: true
                    Accessible.name: "Open " + entry.modelData.subject + " in Gmail"
                    onClicked: Qt.openUrlExternally(page.gmailUrl + "#inbox/" + entry.modelData.thread)
                }
            }
            Label {
                text: entry.modelData.from
                font.pixelSize: 12
            }
        }
    }
}
