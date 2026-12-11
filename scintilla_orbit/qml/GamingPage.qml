import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

// Leistungsmodi (über pkexec scintilla-power), ihr aktueller Zustand, der Gaming-Check und der Steam-Tipp.
Flickable {
    id: page
    // Wahr, solange die Seite zu sehen ist: Dann liest sie den Zustand neu.
    property bool active: false
    readonly property var power: backend.power
    readonly property var checks: backend.gamingChecks
    readonly property var modes: [
        { id: "power-saver", text: "Longest battery life. The CPU holds back and stays quiet." },
        { id: "balanced", text: "The default for everyday use." },
        { id: "performance", text: "Full CPU power, with more heat and fan noise." },
        { id: "gaming", text: "Performance plus scheduler and kernel tuning, Nvidia GPU kept awake." }
    ]

    onActiveChanged: if (active) backend.refreshGaming()

    contentHeight: column.implicitHeight + 56
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    ColumnLayout {
        id: column
        x: 28
        y: 28
        width: page.width - 56
        spacing: 18

        PageHeader {
            Layout.fillWidth: true
            title: Lang.tr("Gaming")
            subtitle: Lang.tr("Pick a power mode and check that the gaming setup is complete.")
            PillButton {
                text: Lang.tr("Refresh")
                onClicked: backend.refreshGaming()
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: width > 860 ? 4 : 2
            rowSpacing: 16
            columnSpacing: 16
            Repeater {
                model: page.modes
                delegate: ModeCard {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    title: Lang.modeName(modelData.id)
                    detail: Lang.tr(modelData.text)
                    special: modelData.id === "gaming"
                    active: page.power.available && page.power.mode === modelData.id
                    pending: page.power.pending === modelData.id
                    enabled: page.power.available && !page.power.busy
                    onClicked: backend.setPowerMode(modelData.id)
                }
            }
        }

        OText {
            Layout.fillWidth: true
            visible: !page.power.available
            text: Lang.tr("The helper scintilla-power is missing. Run: bash install.sh apps")
            color: Theme.yellow
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }
        OText {
            Layout.fillWidth: true
            text: Lang.tr("Gaming lasts until the next reboot and drains the battery faster. Best used on the charger.")
            color: Theme.fgMuted
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }
        OText {
            Layout.fillWidth: true
            Layout.topMargin: -12
            text: Lang.tr("Gigabyte's fan modes are not available on Linux.")
            color: Theme.fgDim
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }

        // Was gerade wirklich gesetzt ist.
        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: 104
            revealDelay: 100
            visible: page.power.available
            CardTitle {
                id: stateTitle
                width: parent.width
                title: Lang.tr("Current state")
                extra: page.power.gaming ? Lang.tr("Gaming mode is on") : ""
                extraColor: Theme.accentBright
            }
            RowLayout {
                anchors.top: stateTitle.bottom
                anchors.topMargin: 12
                width: parent.width
                spacing: 28
                Repeater {
                    model: [
                        { label: "Power profile", value: page.power.ppd },
                        { label: "CPU preference (EPP)", value: page.power.epp },
                        { label: "Scheduler", value: [(page.power.scx || "").split("_").slice(0, 2).join(" "), page.power.scxFlags].filter(s => s).join(" ") },
                        { label: "Nvidia power saving", value: page.power.nvidiaPm === "on" ? Lang.tr("off, GPU stays awake") : page.power.nvidiaPm === "auto" ? Lang.tr("automatic") : page.power.nvidiaPm }
                    ]
                    delegate: Column {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        spacing: 2
                        OText { width: parent.width; text: Lang.tr(parent.modelData.label); color: Theme.fgMuted; font.pixelSize: 12 }
                        OText {
                            width: parent.width
                            text: parent.modelData.value || "–"
                            mono: true
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: list.implicitHeight + 70
            revealDelay: 160
            CardTitle {
                id: checksTitle
                width: parent.width
                title: Lang.tr("Gaming check")
                extra: page.checks.length ? Lang.tr("%1 of %2 OK", page.checks.filter(c => c.status === "OK").length, page.checks.length) : ""
            }
            Column {
                id: list
                anchors.top: checksTitle.bottom
                anchors.topMargin: 12
                width: parent.width
                spacing: 2
                OText {
                    visible: page.checks.length === 0
                    text: Lang.tr("Loading…")
                    color: Theme.fgMuted
                }
                Repeater {
                    model: page.checks
                    delegate: Rectangle {
                        required property var modelData
                        width: list.width
                        height: Math.max(36, detail.implicitHeight + 16)
                        radius: 8
                        color: modelData.status === "WARN" ? Theme.alpha(Theme.yellow, 0.06) : "transparent"
                        StatusDot {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            size: 8
                            color: Theme.statusColor(parent.modelData.status)
                        }
                        OText {
                            id: name
                            x: 32
                            width: 130
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData.name
                            font.weight: Font.Bold
                            font.pixelSize: 13
                        }
                        OText {
                            id: detail
                            anchors.left: name.right
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: Lang.tr(parent.modelData.detail)
                            color: parent.modelData.status === "OK" ? Theme.fgMuted : Theme.statusColor(parent.modelData.status)
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                }
            }
        }

        // Die Startoption eines Spiels lässt sich nicht prüfen, daher nur als Tipp zum Kopieren.
        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: 92
            revealDelay: 220
            RowLayout {
                anchors.fill: parent
                spacing: 16
                Column {
                    Layout.fillWidth: true
                    spacing: 4
                    OText {
                        width: parent.width
                        text: backend.launchOptions
                        mono: true
                        color: Theme.accentBright
                        font.pixelSize: 14
                    }
                    OText {
                        width: parent.width
                        text: Lang.tr("Tip: set this as the launch option of a game in Steam (Properties > General). Orbit cannot check it.")
                        color: Theme.fgMuted
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }
                PillButton {
                    text: Lang.tr("Copy")
                    onClicked: backend.copyText(backend.launchOptions)
                }
            }
        }
    }
}
