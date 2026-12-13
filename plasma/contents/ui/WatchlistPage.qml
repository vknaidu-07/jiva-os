import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import "Design.js" as Design
import "Finance.js" as Finance

ColumnLayout {
    id: page
    objectName: "jivaWatchlistPage"
    required property var watchlist
    property bool feedExpanded: false
    property string feedback: ""
    readonly property var connection: watchlist.connector
    readonly property var google: connection?.state ?? ({})
    readonly property bool waiting: Boolean(connection?.pending || google.busy)
    spacing: 12

    component Message: Text {
        Layout.fillWidth: true
        color: Design.color.secondary
        font.family: Design.bodyFont
        font.pixelSize: 13
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
    }

    function addLink() {
        const code = Finance.readQuoteLink(link.text);
        if (!code) {
            feedback = "Paste a Google Finance quote link.";
            return;
        }
        if (!watchlist.add([code])) {
            feedback = watchlist.symbols.includes(code) ? "Already in your watchlist." : "Your watchlist is full.";
            return;
        }
        feedback = "Added " + code;
        link.clear();
    }

    FileDialog {
        id: oauthFile
        title: "Choose your Google desktop OAuth JSON"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Google OAuth files (*.json)"]
        onAccepted: page.connection.invoke("ImportClient", selectedFile.toString())
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6
        JivaButton {
            text: "Open Google Finance"
            onClicked: Qt.openUrlExternally("https://www.google.com/finance/")
        }
        JivaButton {
            text: page.feedExpanded ? "Hide price settings" : "Price settings"
            quiet: true
            onClicked: page.feedExpanded = !page.feedExpanded
        }
        JivaButton {
            visible: Boolean(page.google.connected)
            text: "Refresh prices"
            quiet: true
            enabled: page.watchlist.symbols.length > 0 && !page.waiting
            onClicked: page.connection.refresh(true)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        JivaField {
            id: link
            objectName: "jivaQuoteLink"
            Layout.fillWidth: true
            placeholderText: "Paste a Google Finance quote link"
            Accessible.name: "Google Finance quote link"
            onAccepted: page.addLink()
        }
        JivaButton {
            objectName: "jivaAddQuote"
            text: "Add"
            primary: true
            enabled: link.text.trim().length > 0
            onClicked: page.addLink()
        }
    }

    Message {
        visible: text.length > 0
        text: page.feedback || (watchlist.symbols.length === 0 ? "Drag a quote link here or onto the desktop." : "")
    }

    Message { text: page.watchlist.feedStatus() }

    Loader {
        Layout.fillWidth: true
        active: page.feedExpanded
        sourceComponent: Component {
            ColumnLayout {
                spacing: 8
                Message { text: "Jiva uses a private sheet in your Google account to check prices. Drop or paste each quote you want to follow." }
                Message { visible: !page.connection; text: "Connect Google from the Jiva Linux desktop." }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: Boolean(page.connection)
                    JivaButton {
                        objectName: "jivaImportGoogleClient"
                        visible: !page.google.connected
                        text: page.google.client ? "Replace OAuth file" : "Import Google OAuth file"
                        quiet: Boolean(page.google.client)
                        enabled: !page.waiting
                        onClicked: oauthFile.open()
                    }
                    JivaButton {
                        visible: Boolean(page.google.client && !page.google.connected && page.google.busy !== "signingIn")
                        text: "Connect Google"
                        primary: true
                        enabled: !page.waiting
                        onClicked: page.connection.connectGoogle()
                    }
                    JivaButton {
                        visible: page.google.busy === "signingIn"
                        text: "Cancel sign-in"
                        enabled: !page.connection?.pending
                        onClicked: page.connection.invoke("Cancel")
                    }
                    JivaButton {
                        visible: Boolean(page.google.sheet)
                        text: "Open private quote sheet"
                        onClicked: Qt.openUrlExternally(page.google.sheet)
                    }
                    JivaButton {
                        visible: Boolean(page.google.connected || page.google.sheet)
                        text: "Disconnect Google"
                        quiet: true
                        enabled: !page.waiting
                        onClicked: page.connection.invoke("Disconnect")
                    }
                }
            }
        }
    }

    Repeater {
        model: page.watchlist.symbols
        delegate: ColumnLayout {
            id: row
            required property string modelData
            Layout.fillWidth: true
            spacing: 2
            Rectangle { Layout.fillWidth: true; height: 1; color: Design.color.subtleEdge }
            RowLayout {
                Layout.fillWidth: true
                JivaButton {
                    text: row.modelData
                    objectName: "jivaQuoteRow"
                    Layout.fillWidth: true
                    quiet: true
                    onClicked: page.watchlist.open(row.modelData)
                }
                Text {
                    readonly property string change: page.watchlist.changeLabel(row.modelData)
                    text: page.watchlist.priceLabel(row.modelData) + (change ? "  " + change : "")
                    visible: text.length > 0
                    color: Design.color.text
                    font.family: Design.bodyFont
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    Layout.maximumWidth: page.width * 0.37
                }
                JivaButton {
                    objectName: "jivaRemoveQuote"
                    text: "Remove"
                    Accessible.name: "Remove " + row.modelData
                    quiet: true
                    onClicked: {
                        page.watchlist.remove(row.modelData);
                        page.feedback = "";
                    }
                }
            }
            Message {
                visible: text.length > 0
                text: {
                    const tradeTime = page.watchlist.quotes[row.modelData]?.tradeTime;
                    return tradeTime ? "Last trade " + tradeTime + " UTC" : "";
                }
            }
        }
    }
}
