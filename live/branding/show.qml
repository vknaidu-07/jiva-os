import QtQuick

Rectangle {
    color: "#0c0c0d"

    Image {
        id: wallpaper
        anchors.fill: parent
        source: "wallpaper.png"
        fillMode: Image.PreserveAspectCrop
        opacity: 0.15

        NumberAnimation on opacity {
            to: 1
            duration: 650
            easing.type: Easing.OutCubic
            running: true
        }
    }

    Image {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 21
        width: 138
        height: 42
        fillMode: Image.PreserveAspectFit
        source: "logo.png"
    }
}
