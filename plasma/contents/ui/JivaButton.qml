import QtQuick
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design

Controls.Button {
    id: button

    property bool primary: false
    property bool quiet: false
    implicitHeight: 40
    implicitWidth: Math.max(44, implicitContentWidth + 24)
    padding: 8
    leftPadding: 12
    rightPadding: 12
    hoverEnabled: true
    font.family: Design.bodyFont
    font.pixelSize: 13

    background: Rectangle {
        radius: 11
        color: button.down ? Design.color.accentSoft
            : button.hovered ? "#343438"
            : button.primary ? "#762631"
            : button.quiet ? "transparent" : "#242427"
        border.color: button.visualFocus ? Design.color.accent
            : button.quiet && !button.hovered ? "transparent" : Design.color.edge
        border.width: button.visualFocus ? 2 : 1
    }

    contentItem: Text {
        text: button.text
        color: button.enabled ? Design.color.text : Design.color.secondary
        font: button.font
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
