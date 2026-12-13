import QtQuick
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design

Controls.CheckBox {
    id: check
    implicitHeight: 36
    font.family: Design.bodyFont
    font.pixelSize: 13
    Accessible.name: text

    indicator: Rectangle {
        width: 17
        height: 17
        radius: 4
        x: 2
        y: (check.height - height) / 2
        color: check.checked ? "#b52635" : Design.color.deep
        border.color: check.visualFocus || check.checked ? Design.color.accent : "#78787e"
        Text {
            anchors.centerIn: parent
            visible: check.checked
            text: "✓"
            color: "white"
            font.pixelSize: 12
        }
    }

    contentItem: Text {
        text: check.text
        textFormat: Text.PlainText
        leftPadding: 30
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        font.family: Design.bodyFont
        font.pixelSize: check.font.pixelSize
        font.strikeout: check.checked
        color: check.checked ? Design.color.secondary : Design.color.text
    }
}
