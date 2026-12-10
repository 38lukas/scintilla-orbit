import QtQuick
import QtQuick.Layouts

// Linke Navigation: Logo oben, Seiten, unten die gerade laufende Aktion.
Rectangle {
    id: side
    property int current: 0
    property bool animating: true
    signal selected(int index)
    // Klick auf den laufenden Ablauf: zu seiner Seite springen.
    signal showRun(string flow)

    readonly property var health: backend.health
    readonly property var updates: backend.updates
    readonly property int problems: (health.warnings || 0) + (health.failures || 0)

    color: Theme.alpha(Theme.bg, 0.62)
    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Theme.alpha(Theme.fg, 0.05)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 26
        anchors.bottomMargin: 20
        spacing: 4

        RowLayout {
            Layout.leftMargin: 22
            Layout.bottomMargin: 26
            spacing: 12
            Image {
                id: logo
                source: "../assets/logo.svg"
                sourceSize: Qt.size(84, 84)
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                RotationAnimation on rotation {
                    running: side.animating
                    from: 0; to: 360
                    duration: 120000
                    loops: Animation.Infinite
                }
            }
            Column {
                OText {
                    text: "Scintilla"
                    font.pixelSize: 19
                    font.weight: Font.ExtraBold
                }
                OText {
                    text: "ORBIT"
                    color: Theme.accentBright
                    font.pixelSize: 11
                    font.letterSpacing: 4
                    font.weight: Font.Bold
                }
            }
        }

        NavButton {
            Layout.fillWidth: true
            text: "Overview"
            icon: "../assets/logo.svg"
            active: side.current === 0
            onClicked: side.selected(0)
        }
        NavButton {
            Layout.fillWidth: true
            text: "Install"
            icon: "../assets/install.svg"
            active: side.current === 1
            onClicked: side.selected(1)
        }
        NavButton {
            Layout.fillWidth: true
            text: "Update & Health"
            icon: "../assets/doctor.svg"
            active: side.current === 2
            badge: side.problems > 0 ? String(side.problems) : (side.updates.total > 0 ? String(side.updates.total) : "")
            badgeColor: (side.health.failures || 0) > 0 ? Theme.red : (side.problems > 0 ? Theme.yellow : Theme.accent)
            onClicked: side.selected(2)
        }
        NavButton {
            Layout.fillWidth: true
            text: "Snapshots"
            icon: "../assets/snapshot.svg"
            active: side.current === 3
            onClicked: side.selected(3)
        }

        Item { Layout.fillHeight: true }

        // Laufender Ablauf; pulsiert und springt beim Klick zu seiner Seite.
        Rectangle {
            id: run
            readonly property var term: backend.terminal
            readonly property bool waiting: (term.prompt.kind || "") !== ""
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.preferredHeight: 56
            radius: 12
            visible: backend.actionRunning !== ""
            color: Theme.alpha(waiting ? Theme.yellow : Theme.accent, runMouse.containsMouse ? 0.16 : 0.1)
            border.width: 1
            border.color: Theme.alpha(waiting ? Theme.yellow : Theme.accent, 0.3)
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10
                StatusDot { color: run.waiting ? Theme.yellow : Theme.accentBright; pulse: true; size: 8 }
                Column {
                    Layout.fillWidth: true
                    OText {
                        width: parent.width
                        text: backend.actionRunning
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }
                    OText {
                        width: parent.width
                        text: run.waiting ? "waiting for your answer" : "running"
                        color: run.waiting ? Theme.yellow : Theme.fgMuted
                        font.pixelSize: 11
                    }
                }
            }
            MouseArea {
                id: runMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: side.showRun(run.term.flow)
            }
        }

        OText {
            Layout.leftMargin: 22
            Layout.topMargin: 8
            text: "Scintilla OS · Arch · Plasma"
            color: Theme.fgDim
            font.pixelSize: 11
        }
    }
}
