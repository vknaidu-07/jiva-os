import QtQuick
import org.kde.bluezqt as Bluez
import org.kde.kcmutils as Kcm
import org.kde.notificationmanager as Notifications
import org.kde.plasma.networkmanagement as Network
import org.kde.plasma.private.battery as Battery
import org.kde.plasma.private.brightnesscontrolplugin as Display
import org.kde.plasma.private.volume as Audio
import org.kde.plasma.workspace.dbus as DBus
import "Design.js" as Design

Item {
    id: backend
    visible: false
    property bool active: false
    property date now: new Date()
    property string lockError: ""
    property bool locking: false
    property string powerError: ""
    property string requestedProfile: ""
    readonly property bool changingProfile: requestedProfile.length > 0
    readonly property var sink: Audio.PreferredDevice.sink
    readonly property bool soundAvailable: Boolean(sink && sink.name !== "auto_null")
    readonly property string outputName: soundAvailable ? sink.description || sink.name : ""
    readonly property int volume: soundAvailable ? Math.round(sink.volume * 100 / Audio.PulseAudio.NormalVolume) : 0
    readonly property bool muted: soundAvailable && sink.muted
    readonly property alias displays: brightness.displays
    readonly property alias brightnessAvailable: brightness.isBrightnessAvailable
    readonly property string activeProfile: power.properties.ActiveProfile ?? ""
    readonly property var profiles: Array.from(
        power.properties.Profiles ?? [], profile => String(profile.Profile ?? "")).filter(Boolean)
    readonly property bool hasBattery: battery.hasInternalBatteries && battery.hasCumulative
    readonly property int batteryPercent: hasBattery ? battery.percent : 0
    readonly property bool onExternalPower: battery.pluggedIn
    readonly property bool wifiAvailable: devices.wirelessDeviceAvailable && networkState.wirelessHwEnabled
        && !Network.Configuration.airplaneModeEnabled
    readonly property bool wifiOn: wifiAvailable && networkState.wirelessEnabled
    readonly property bool bluetoothAvailable: Bluez.Manager.operational && Bluez.Manager.adapters.length > 0
    readonly property bool bluetoothOn: bluetoothAvailable && Bluez.Manager.bluetoothOperational
    readonly property bool quiet: notificationSettings.notificationsInhibitedUntil > now
    readonly property bool automaticQuiet: notificationSettings.notificationsInhibitedByApplication
        || (notificationSettings.inhibitNotificationsWhenFullscreen && notificationSettings.fullscreenFocused)
        || (notificationSettings.inhibitNotificationsWhenScreensMirrored && notificationSettings.screensMirrored)

    onActiveChanged: {
        if (active) {
            now = new Date();
            lockError = "";
            powerError = "";
            if (!changingProfile)
                power.updateAll();
        }
    }

    Audio.SinkModel { }
    Battery.BatteryControlModel { id: battery }
    Display.ScreenBrightnessControl { id: brightness }
    Network.AvailableDevices { id: devices }
    Network.EnabledConnections { id: networkState }
    Network.Handler { id: network }
    Notifications.Settings { id: notificationSettings }
    DBus.Properties {
        id: power
        busType: DBus.BusType.System
        service: "org.freedesktop.UPower.PowerProfiles"
        path: "/org/freedesktop/UPower/PowerProfiles"
        iface: service
        onRefreshed: {
            if (!backend.changingProfile)
                return;
            if (backend.activeProfile !== backend.requestedProfile)
                backend.powerError = "Linux did not apply the requested power mode.";
            backend.requestedProfile = "";
        }
    }

    Timer {
        id: verifyProfile
        interval: 500
        onTriggered: power.updateAll()
    }

    Timer {
        interval: 10000
        repeat: true
        running: backend.active
        onTriggered: backend.now = new Date()
    }

    function setVolume(percent) {
        if (soundAvailable)
            sink.volume = Math.round(Audio.PulseAudio.NormalVolume * Design.clamp(percent, 0, 100) / 100);
    }

    function toggleMute() {
        if (soundAvailable)
            sink.muted = !sink.muted;
    }

    function setBrightness(name, percent, maximum) {
        if (brightnessAvailable && maximum > 0)
            brightness.setBrightness(name, Math.round(Design.clamp(percent, 0, 100) * maximum / 100));
    }

    function setProfile(profile) {
        if (changingProfile || !profiles.includes(profile) || profile === activeProfile)
            return;
        requestedProfile = profile;
        powerError = "";
        power.properties.ActiveProfile = profile;
        verifyProfile.restart();
    }

    function toggleWifi() {
        if (wifiAvailable)
            network.enableWireless(!wifiOn);
    }

    function toggleBluetooth() {
        if (!bluetoothAvailable)
            return;
        if (bluetoothOn) {
            Bluez.Manager.bluetoothBlocked = true;
        } else {
            Bluez.Manager.bluetoothBlocked = false;
            const adapter = Bluez.Manager.usableAdapter || Bluez.Manager.adapters[0];
            if (adapter && !adapter.powered)
                adapter.powered = true;
        }
    }

    function toggleQuiet() {
        now = new Date();
        if (quiet) {
            notificationSettings.notificationsInhibitedUntil = undefined;
        } else {
            const until = new Date(now);
            until.setFullYear(until.getFullYear() + 1);
            notificationSettings.notificationsInhibitedUntil = until;
        }
        notificationSettings.save();
    }

    function openSettings(page) {
        Kcm.KCMLauncher.openSystemSettings(page);
    }

    function lockScreen(onLocked) {
        if (locking)
            return;
        locking = true;
        lockError = "";
        DBus.SessionBus.asyncCall({
            service: "org.freedesktop.ScreenSaver",
            path: "/ScreenSaver",
            iface: "org.freedesktop.ScreenSaver",
            member: "Lock",
            signature: "()"
        }, () => {
            locking = false;
            onLocked();
        }, () => {
            locking = false;
            lockError = "Could not lock the screen.";
        });
    }
}
