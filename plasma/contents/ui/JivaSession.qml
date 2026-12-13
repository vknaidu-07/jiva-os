pragma Singleton
import QtQuick

QtObject {
    signal launcherRequested(int screen)
    signal controlsRequested(int screen)
}
