import QtQuick
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design

Controls.TextField {
    id: field
    implicitHeight: 44
    padding: 12
    color: Design.color.text
    placeholderTextColor: Design.color.secondary
    selectionColor: "#a72e3e"
    selectedTextColor: "white"
    selectByMouse: true
    maximumLength: 100
    font.family: Design.bodyFont
    font.pixelSize: 14
    background: Rectangle {
        radius: 10
        color: Design.color.deep
        border.color: field.activeFocus ? Design.color.accent : Design.color.edge
        border.width: field.activeFocus ? 2 : 1
    }
}
