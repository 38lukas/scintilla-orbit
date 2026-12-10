"""Startet Scintilla Orbit: Qt-Anwendung, Backend und QML-Oberfläche."""

import argparse
import signal
import sys
from pathlib import Path

PACKAGE_DIR = Path(__file__).resolve().parent
QML_MAIN = PACKAGE_DIR / "qml" / "Main.qml"
ICON_FILE = PACKAGE_DIR.parent / "data" / "scintilla-orbit.svg"
SCREENSHOT_DELAY_MS = 4000


# Liest die Kommandozeile.
def parse_args(argv):
    parser = argparse.ArgumentParser(prog="scintilla-orbit", description="Scintilla OS dashboard")
    parser.add_argument("--screenshot", metavar="PATH", help="save a screenshot after a few seconds and quit")
    parser.add_argument("--page", choices=["overview", "install", "health", "snapshots"], default="overview",
                        help="page to open at start")
    return parser.parse_args(argv)


# Speichert ein Bild des Fensters und beendet die App.
def save_screenshot(app, window, path):
    image = window.grabWindow()
    ok = not image.isNull() and image.save(path)
    print(f"Screenshot {'saved to' if ok else 'failed:'} {path}")
    app.exit(0 if ok else 1)


def main(argv=None):
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        from PySide6.QtCore import QTimer, QUrl
        from PySide6.QtGui import QGuiApplication, QIcon
        from PySide6.QtQml import QQmlApplicationEngine
        from PySide6.QtQuickControls2 import QQuickStyle
    except ImportError:
        print("PySide6 is missing. Install it with: sudo pacman -S pyside6", file=sys.stderr)
        return 1
    from .backend import Backend

    # Eigene Komponenten auf Basic, damit der Plasma-Stil nichts überschreibt.
    QQuickStyle.setStyle("Basic")
    app = QGuiApplication(sys.argv[:1])
    app.setApplicationName("Scintilla Orbit")
    app.setOrganizationName("Scintilla")
    app.setDesktopFileName("scintilla-orbit")
    app.setWindowIcon(QIcon.fromTheme("scintilla-orbit", QIcon(str(ICON_FILE))))

    backend = Backend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.setInitialProperties({"startPage": args.page})
    engine.load(QUrl.fromLocalFile(str(QML_MAIN)))
    if not engine.rootObjects():
        print("Could not load the QML interface.", file=sys.stderr)
        return 1
    window = engine.rootObjects()[0]

    app.aboutToQuit.connect(backend.shutdown)
    backend.start()
    if args.screenshot:
        QTimer.singleShot(SCREENSHOT_DELAY_MS, lambda: save_screenshot(app, window, args.screenshot))
    # Strg+C im Terminal beendet die App sofort.
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    return app.exec()
