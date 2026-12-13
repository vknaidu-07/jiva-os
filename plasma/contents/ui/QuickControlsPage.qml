import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design

ColumnLayout {
    id: page
    objectName: "jivaQuickControls"
    required property var home
    readonly property var backend: home.quickControls
    spacing: 13

    function profileLabel(profile) {
        switch (profile) {
        case "power-saver": return "Power saver";
        case "balanced": return "Balanced";
        case "performance": return "Performance";
        default: return profile;
        }
    }

    component Caption: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        font.family: Design.bodyFont
        font.pixelSize: 13
        color: Design.color.secondary
        wrapMode: Text.Wrap
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        height: 1
        color: Design.color.subtleEdge
    }

    component Toggle: Controls.AbstractButton {
        id: tile
        required property string status
        property bool selected: false
        Layout.fillWidth: true
        Layout.minimumWidth: 112
        implicitHeight: 62
        padding: 10
        leftPadding: 13
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        Accessible.description: status
        Accessible.checkable: true
        Accessible.checked: selected
        background: Rectangle {
            radius: 12
            color: tile.selected ? Design.color.accentSoft
                : tile.hovered && tile.enabled ? "#27272a" : "#1c1c1f"
            border.color: tile.visualFocus ? Design.color.accent
                : tile.selected ? "#8d313a" : Design.color.subtleEdge
            border.width: tile.visualFocus ? 2 : 1
        }
        contentItem: Column {
            spacing: 3
            Text {
                width: parent.width
                text: tile.text
                textFormat: Text.PlainText
                color: tile.enabled ? Design.color.text : Design.color.secondary
                font.family: Design.bodyFont
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: tile.status
                textFormat: Text.PlainText
                color: tile.selected ? "#f6a2a9" : Design.color.secondary
                font.family: Design.bodyFont
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    component Level: Controls.Slider {
        id: slider
        Layout.fillWidth: true
        Layout.minimumWidth: 70
        implicitHeight: 44
        leftPadding: 10
        rightPadding: 10
        from: 0
        to: 100
        stepSize: 1
        focusPolicy: Qt.StrongFocus
        background: Rectangle {
            x: slider.leftPadding
            y: (slider.height - height) / 2
            width: slider.availableWidth
            height: 5
            radius: height / 2
            color: Design.color.edge
            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: parent.radius
                color: slider.enabled ? Design.color.accent : Design.color.secondary
            }
        }
        handle: Rectangle {
            width: 18
            height: width
            radius: width / 2
            x: slider.leftPadding + slider.visualPosition * slider.availableWidth - width / 2
            y: (slider.height - height) / 2
            color: slider.enabled ? Design.color.text : Design.color.secondary
            border.color: slider.visualFocus || slider.pressed ? Design.color.accent : Design.color.edge
            border.width: slider.visualFocus || slider.pressed ? 2 : 1
        }
    }

    Caption {
        visible: !page.backend
        text: "Quick controls are available in the Jiva Linux desktop."
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.width >= 430 ? 3 : page.width >= 240 ? 2 : 1
        visible: Boolean(page.backend)
        columnSpacing: 8
        rowSpacing: 8
        uniformCellWidths: true
        Toggle {
            objectName: "jivaWifiToggle"
            text: "Wi-Fi"
            enabled: page.backend?.wifiAvailable ?? false
            selected: page.backend?.wifiOn ?? false
            status: enabled ? (selected ? "On" : "Off") : "Unavailable"
            onClicked: page.backend.toggleWifi()
        }
        Toggle {
            objectName: "jivaBluetoothToggle"
            text: "Bluetooth"
            enabled: page.backend?.bluetoothAvailable ?? false
            selected: page.backend?.bluetoothOn ?? false
            status: enabled ? (selected ? "On" : "Off") : "Unavailable"
            onClicked: page.backend.toggleBluetooth()
        }
        Toggle {
            objectName: "jivaQuietToggle"
            text: "Do Not Disturb"
            selected: (page.backend?.quiet ?? false) || (page.backend?.automaticQuiet ?? false)
            status: page.backend?.quiet ? "On" : (selected ? "On automatically" : "Off")
            enabled: !(page.backend?.automaticQuiet ?? false) || (page.backend?.quiet ?? false)
            onClicked: page.backend.toggleQuiet()
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        visible: Boolean(page.backend)
        RowLayout {
            Layout.fillWidth: true
            Caption {
                text: "Output volume"
                color: Design.color.text
            }
            JivaButton {
                objectName: "jivaMuteOutput"
                text: page.backend?.muted ? "Unmute" : "Mute"
                enabled: page.backend?.soundAvailable ?? false
                quiet: true
                onClicked: page.backend.toggleMute()
            }
        }
        Caption {
            text: page.backend?.outputName || "No audio output available"
            font.pixelSize: 12
        }
        RowLayout {
            Layout.fillWidth: true
            Level {
                objectName: "jivaVolumeLevel"
                Accessible.name: "Output volume"
                value: page.backend?.volume ?? 0
                enabled: page.backend?.soundAvailable ?? false
                onMoved: page.backend.setVolume(value)
            }
            Caption {
                Layout.fillWidth: false
                Layout.preferredWidth: 42
                horizontalAlignment: Text.AlignRight
                text: page.backend?.soundAvailable ? page.backend.volume + "%" : "–"
            }
        }
    }

    Separator { visible: Boolean(page.backend) }

    Caption {
        visible: Boolean(page.backend)
        text: "Display brightness"
        color: Design.color.text
    }

    Caption {
        visible: Boolean(page.backend) && !page.backend.brightnessAvailable
        text: "No adjustable display detected."
    }

    Repeater {
        model: page.backend?.displays ?? null
        delegate: RowLayout {
            id: displayRow
            required property string displayName
            required property string label
            required property int brightness
            required property int maxBrightness
            Layout.fillWidth: true
            visible: maxBrightness > 0
            readonly property int percent: maxBrightness > 0 ? Math.round(100 * brightness / maxBrightness) : 0
            Caption {
                text: displayRow.label || displayRow.displayName
                Layout.fillWidth: false
                Layout.preferredWidth: Math.min(170, page.width * 0.38)
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            Level {
                objectName: "jivaBrightnessLevel"
                Accessible.name: "Brightness for " + (displayRow.label || displayRow.displayName)
                value: displayRow.percent
                onMoved: page.backend.setBrightness(displayRow.displayName, value, displayRow.maxBrightness)
            }
            Caption {
                Layout.fillWidth: false
                Layout.preferredWidth: 42
                horizontalAlignment: Text.AlignRight
                text: displayRow.percent + "%"
            }
        }
    }

    Separator { visible: Boolean(page.backend) }

    RowLayout {
        Layout.fillWidth: true
        visible: Boolean(page.backend)
        Caption {
            text: "Power mode"
            color: Design.color.text
        }
        Caption {
            Layout.fillWidth: false
            visible: page.backend?.hasBattery ?? false
            text: (page.backend?.batteryPercent ?? 0) + "%" + (page.backend?.onExternalPower ? " · Plugged in" : "")
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 7
        visible: Boolean(page.backend)
        Repeater {
            model: page.backend?.profiles ?? []
            delegate: JivaButton {
                required property string modelData
                objectName: "jivaPowerProfile-" + modelData
                text: page.profileLabel(modelData)
                primary: modelData === page.backend?.activeProfile
                enabled: !(page.backend?.changingProfile ?? false)
                onClicked: page.backend.setProfile(modelData)
            }
        }
        Caption {
            visible: !(page.backend?.profiles?.length ?? 0)
            text: "Power profiles are unavailable."
        }
    }

    Caption {
        visible: text.length > 0
        text: page.backend?.powerError || page.backend?.lockError || ""
    }

    Flow {
        Layout.fillWidth: true
        spacing: 5
        visible: Boolean(page.backend)
        JivaButton {
            objectName: "jivaNetworkSettings"
            text: "Network settings"
            quiet: true
            onClicked: page.backend.openSettings("kcm_networkmanagement")
        }
        JivaButton {
            text: "Sound settings"
            quiet: true
            onClicked: page.backend.openSettings("kcm_pulseaudio")
        }
        JivaButton {
            text: "Power settings"
            quiet: true
            onClicked: page.backend.openSettings("kcm_powerdevilprofilesconfig")
        }
        JivaButton {
            objectName: "jivaLockFromControls"
            text: "Lock screen"
            quiet: true
            enabled: !(page.backend?.locking ?? false)
            onClicked: {
                const desktop = page.home;
                page.backend.lockScreen(() => desktop.hide());
            }
        }
    }
}
