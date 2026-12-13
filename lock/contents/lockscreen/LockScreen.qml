import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker
import "../shared" as Jiva
import "PinSupport.js" as PinSupport

FocusScope {
    id: greeter
    property bool locked: true
    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false
    signal suspendToRam()
    signal suspendToDisk()

    property bool entering: false
    property bool submitting: false
    property bool authenticated: false
    property bool pinMode: false
    property string statusMessage: ""
    readonly property bool reducedMotion: Kirigami.Units.shortDuration === 0

    focus: true
    implicitWidth: 800
    implicitHeight: 600

    function beginEntry() {
        if (entering)
            return;
        entering = true;
        statusMessage = "";
        if (!retry.running && authenticator.state === ScreenLocker.Authenticators.Idle)
            authenticator.startAuthenticating();
        Qt.callLater(scene.focusPassword);
    }

    function stopEntry() {
        if (submitting || authenticated)
            return;
        entering = false;
        pinMode = false;
        statusMessage = "";
        scene.clearPassword();
        greeter.forceActiveFocus();
    }

    Keys.onReturnPressed: (event) => {
        if (!entering) {
            beginEntry();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: (event) => {
        if (!entering) {
            beginEntry();
            event.accepted = true;
        }
    }
    Keys.onEscapePressed: stopEntry()

    Jiva.KdeMedia { id: player }

    LockArtwork {
        id: artwork
        playing: player.playing
        reportedUrl: String(player.artwork)
    }

    PlaybackLyrics {
        id: lyrics
        media: player
        catalogText: config?.jivaLyricCatalog ?? "[]"
        onlineText: onlineLyrics.cuesText
    }

    LockOnlineLyrics {
        id: onlineLyrics
        media: player
        active: greeter.locked && greeter.viewVisible && !greeter.authenticated && player.playing && !lyrics.importedCues.length
    }

    Timer {
        id: retry
        interval: 3000
        onTriggered: {
            if (greeter.entering && authenticator.state === ScreenLocker.Authenticators.Idle)
                authenticator.startAuthenticating();
        }
    }

    Timer {
        id: finishUnlock
        interval: greeter.reducedMotion ? 0 : 280
        onTriggered: {
            if (greeter.authenticated && authenticator.unlocked)
                Qt.quit();
        }
    }

    LockScene {
        id: scene
        anchors.fill: parent
        focus: true
        showingPassword: greeter.entering
        pinAvailable: PinSupport.available
        pinMode: greeter.pinMode
        isSubmitting: greeter.submitting
        isAuthenticated: greeter.authenticated
        canSubmit: authenticator.promptForSecret.length > 0 && !retry.running && !greeter.submitting && !greeter.authenticated
        userLabel: kscreenlocker_userName
        statusMessage: greeter.statusMessage
        media: player
        artworkUrl: artwork.localUrl
        reducedMotion: greeter.reducedMotion
        previousLyric: lyrics.previous
        currentLyric: lyrics.current
        nextLyric: lyrics.next
        highlightedLyric: lyrics.highlighted
        onUnlockRequested: greeter.beginEntry()
        onCancelRequested: greeter.stopEntry()
        onCredentialModeRequested: {
            greeter.pinMode = !greeter.pinMode;
            greeter.statusMessage = "";
            scene.clearPassword();
            scene.focusPassword();
        }
        onPasswordSubmitted: (password) => {
            if (!canSubmit)
                return;
            greeter.submitting = true;
            greeter.statusMessage = "";
            authenticator.respond(greeter.pinMode ? PinSupport.encode(password) : password);
        }
    }

    Connections {
        target: authenticator

        function onPromptForSecretChanged() {
            if (!authenticator.promptForSecret)
                return;
            greeter.submitting = false;
            if (greeter.entering)
                scene.focusPassword();
        }

        function onFailed(kind) {
            if (kind !== ScreenLocker.Authenticator.None)
                return;
            greeter.submitting = false;
            greeter.statusMessage = greeter.pinMode ? qsTr("Device PIN unavailable or incorrect. You can use your password.")
                                                   : qsTr("Password didn’t match. Try again.");
            scene.clearPassword();
            retry.restart();
        }

        function onLoginFailedDelayStarted(kind, worker, duration) {
            if (kind === ScreenLocker.Authenticator.None)
                retry.interval = Math.max(3000, Math.ceil(duration / 1000));
        }

        function onSucceeded() {
            greeter.authenticated = true;
            scene.clearPassword();
            finishUnlock.start();
        }
    }
}
