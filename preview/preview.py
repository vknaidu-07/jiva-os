"""Run the same native QML scene used by Jiva's Plasma desktop layout."""

import argparse
from pathlib import Path
import sys

from PySide6.QtCore import QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reveal", action="store_true", help="Start with the panels open")
    parser.add_argument("--fullscreen", action="store_true", help="Fill the current display")
    args = parser.parse_args()

    app = QGuiApplication([sys.argv[0]])
    app.setOrganizationName("Jiva")
    app.setApplicationName("Jiva Native Preview")

    view = QQuickView()
    view.setTitle("Jiva — Desktop preview")
    view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
    view.resize(1440, 900)
    def on_status(status: QQuickView.Status) -> None:
        if status == QQuickView.Status.Error:
            for error in view.errors():
                print(error.toString(), file=sys.stderr)
            QTimer.singleShot(0, lambda: app.exit(1))
        elif status == QQuickView.Status.Ready:
            if args.fullscreen:
                view.showFullScreen()
            else:
                view.show()
            if args.reveal:
                view.rootObject().reveal()

    view.statusChanged.connect(on_status)
    view.setSource(QUrl.fromLocalFile(str(Path(__file__).with_name("Preview.qml").resolve())))
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
