import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

// Übersicht: Begrüßung mit Uhr, Kacheln für System, GPU, Health, Updates, Snapshots und die drei Aktionen.
Flickable {
    id: page
    property double now: Date.now()
    signal navigate(int index)
    signal requestInstall
    signal requestUpdate
    signal requestSnapshot

    readonly property var sys: backend.system
    readonly property var gpu: backend.gpu
    readonly property var health: backend.health
    readonly property var updates: backend.updates
    readonly property var snaps: backend.snapshots
    readonly property bool idle: backend.actionRunning === ""

    contentHeight: column.implicitHeight + 56
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    // Begrüßung passend zur Tageszeit.
    function greeting() {
        const h = new Date(now).getHours()
        const part = h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
        return backend.userName ? part + ", " + backend.userName : part
    }

    ColumnLayout {
        id: column
        x: 28
        y: 28
        width: page.width - 56
        spacing: 16

        // ── Hero ──
        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: 148
            padding: 26

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: clock.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                OText {
                    Layout.fillWidth: true
                    text: page.greeting()
                    font.pixelSize: 30
                    font.weight: Font.ExtraBold
                }
                OText {
                    Layout.fillWidth: true
                    text: [page.sys.hostname, page.sys.kernel ? "Kernel " + page.sys.kernel : "",
                           page.sys.plasma ? "Plasma " + page.sys.plasma : ""].filter(s => s).join("  ·  ")
                    color: Theme.fgMuted
                    font.pixelSize: 14
                }
                OText {
                    Layout.fillWidth: true
                    text: page.sys.uptime ? "Up for " + Theme.duration(page.sys.uptime) : ""
                    color: Theme.fgDim
                    font.pixelSize: 13
                }
            }

            Column {
                id: clock
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                OText {
                    anchors.right: parent.right
                    text: Qt.formatTime(new Date(page.now), "HH:mm")
                    mono: true
                    color: Theme.accentBright
                    font.pixelSize: 54
                    font.weight: Font.Light
                }
                OText {
                    anchors.right: parent.right
                    text: Qt.formatDate(new Date(page.now), "dddd, d MMMM")
                    color: Theme.fgMuted
                    font.pixelSize: 13
                }
            }
        }

        // ── System und GPU ──
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 214
            spacing: 16

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 2
                revealDelay: 80

                CardTitle {
                    id: sysTitle
                    width: parent.width
                    title: "System"
                    extra: page.sys.temp !== undefined && page.sys.temp !== null ? Math.round(page.sys.temp) + " °C" : ""
                    extraColor: (page.sys.temp || 0) >= 85 ? Theme.red : (page.sys.temp || 0) >= 70 ? Theme.yellow : Theme.fgMuted
                }

                RowLayout {
                    anchors.top: sysTitle.bottom
                    anchors.topMargin: 12
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: 22

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 6

                        RowLayout {
                            spacing: 8
                            OText {
                                text: Math.round(page.sys.cpu || 0) + "%"
                                mono: true
                                font.pixelSize: 30
                                font.weight: Font.DemiBold
                            }
                            OText {
                                text: "CPU"
                                color: Theme.fgDim
                                font.pixelSize: 12
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 6
                            }
                        }
                        Sparkline {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            values: page.sys.cpuHistory || []
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            OText { text: "RAM"; color: Theme.fgDim; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            OText {
                                text: Theme.bytes(page.sys.ramUsed) + " / " + Theme.bytes(page.sys.ramTotal)
                                mono: true
                                color: Theme.fgMuted
                                font.pixelSize: 12
                            }
                        }
                        Bar {
                            Layout.fillWidth: true
                            value: (page.sys.ramPercent || 0) / 100
                            fillColor: (page.sys.ramPercent || 0) > 90 ? Theme.yellow : Theme.accentBright
                        }
                        OText {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            readonly property var bat: page.sys.battery || {}
                            text: bat.present
                                  ? "Battery " + bat.percent + "%" + (bat.plugged === true ? "  ·  on AC power" : bat.plugged === false ? "  ·  on battery" : "")
                                  : (bat.plugged === true ? "On AC power" : "")
                            color: bat.present && bat.percent <= 15 && bat.plugged === false ? Theme.red : Theme.fgMuted
                            font.pixelSize: 12
                        }
                    }

                    Repeater {
                        model: page.sys.disks || []
                        delegate: Ring {
                            required property var modelData
                            Layout.preferredWidth: 100
                            Layout.preferredHeight: 128
                            Layout.alignment: Qt.AlignVCenter
                            value: modelData.percent / 100
                            color: modelData.percent >= 95 ? Theme.red : modelData.percent >= 85 ? Theme.yellow : Theme.accent
                            label: Math.round(modelData.percent) + "%"
                            name: modelData.mount
                            caption: Theme.bytes(modelData.total - modelData.used) + " free"
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                id: gpuCard
                revealDelay: 140

                readonly property color tone: page.gpu.state === "sleeping" ? Theme.blue
                                              : page.gpu.state === "active" ? Theme.accentBright : Theme.fgDim

                CardTitle {
                    id: gpuTitle
                    width: parent.width
                    title: "Nvidia GPU"
                    extra: page.gpu.driver ? "Driver " + page.gpu.driver : ""
                }

                ColumnLayout {
                    anchors.top: gpuTitle.bottom
                    anchors.topMargin: 16
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 10
                    RowLayout {
                        spacing: 12
                        StatusDot {
                            size: 14
                            color: gpuCard.tone
                            pulse: page.gpu.state === "active"
                        }
                        OText {
                            text: page.gpu.present ? (page.gpu.state === "sleeping" ? "Sleeping" : page.gpu.state === "active" ? "Active" : "Unknown")
                                                   : "Not found"
                            font.pixelSize: 26
                            font.weight: Font.Bold
                            color: gpuCard.tone
                        }
                    }
                    OText {
                        Layout.fillWidth: true
                        text: page.gpu.present ? page.gpu.name : "No Nvidia graphics card in this system."
                        color: Theme.fgMuted
                        font.pixelSize: 13
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                    OText {
                        Layout.fillWidth: true
                        visible: page.gpu.present
                        text: page.gpu.state === "sleeping" ? "Powered down, saving battery." : "In use or kept awake by a display."
                        color: Theme.fgDim
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        // ── Health, Updates, Snapshots ──
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 172
            spacing: 16

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                revealDelay: 200
                CardTitle {
                    id: healthTitle
                    width: parent.width
                    title: "Health"
                    extra: page.health.running ? "checking…" : "checked " + Theme.ago(page.health.checkedAt, page.now)
                }
                ColumnLayout {
                    anchors.top: healthTitle.bottom
                    anchors.topMargin: 14
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 10
                    RowLayout {
                        spacing: 18
                        Repeater {
                            model: ["OK", "WARN", "FAIL"]
                            delegate: Row {
                                required property string modelData
                                spacing: 7
                                StatusDot {
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.statusColor(parent.modelData)
                                }
                                OText {
                                    text: (page.health.counts || {})[parent.modelData] || 0
                                    mono: true
                                    font.pixelSize: 24
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                    Repeater {
                        model: (page.health.checks || []).filter(c => c.status === "FAIL" || c.status === "WARN").slice(0, 2)
                        delegate: OText {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.name + ": " + modelData.detail
                            color: Theme.statusColor(modelData.status)
                            font.pixelSize: 12
                        }
                    }
                    OText {
                        Layout.fillWidth: true
                        visible: (page.health.warnings || 0) + (page.health.failures || 0) === 0
                        text: !page.health.available ? page.health.reason
                              : (page.health.checks || []).length ? "All checks passed." : "No check yet."
                        color: Theme.fgMuted
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.navigate(2)
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                revealDelay: 260
                CardTitle {
                    id: updTitle
                    width: parent.width
                    title: "Updates"
                    extra: page.updates.source || ""
                }
                ColumnLayout {
                    anchors.top: updTitle.bottom
                    anchors.topMargin: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 4
                    RowLayout {
                        spacing: 8
                        OText {
                            text: page.updates.known ? String(page.updates.total) : "–"
                            mono: true
                            font.pixelSize: 40
                            font.weight: Font.DemiBold
                            color: page.updates.total > 0 ? Theme.yellow : Theme.green
                        }
                        OText {
                            text: page.updates.total === 1 ? "package" : "packages"
                            color: Theme.fgDim
                            font.pixelSize: 13
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 9
                        }
                    }
                    OText {
                        Layout.fillWidth: true
                        text: page.updates.known ? "pacman " + page.updates.pacman + "  ·  AUR " + page.updates.aur : "Unknown until the health check ran."
                        mono: page.updates.known
                        color: Theme.fgMuted
                        font.pixelSize: 12
                    }
                    OText {
                        Layout.fillWidth: true
                        text: page.updates.commits > 0
                              ? page.updates.commits + " new Scintilla commit" + (page.updates.commits === 1 ? "" : "s") + " fetched"
                              : page.updates.commits === 0 ? "Scintilla OS repo up to date (last fetch)" : "Scintilla OS repo: no upstream info"
                        color: page.updates.commits > 0 ? Theme.accentBright : Theme.fgDim
                        font.pixelSize: 12
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.navigate(2)
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                id: snapCard
                revealDelay: 320
                readonly property var items: page.snaps.items || []
                CardTitle {
                    id: snapTitle
                    width: parent.width
                    title: "Snapshots"
                    extra: snapCard.items.length ? String(snapCard.items.length) + " total" : ""
                }
                ColumnLayout {
                    anchors.top: snapTitle.bottom
                    anchors.topMargin: 12
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 6
                    readonly property var newest: page.snaps.items && page.snaps.items.length ? page.snaps.items[0] : null
                    OText {
                        Layout.fillWidth: true
                        text: parent.newest ? "#" + parent.newest.number + "  " + parent.newest.description : (page.snaps.loading ? "Loading…" : "No snapshots")
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                    OText {
                        Layout.fillWidth: true
                        text: parent.newest ? parent.newest.date : page.snaps.reason || ""
                        mono: !!parent.newest
                        color: Theme.fgMuted
                        font.pixelSize: 12
                        wrapMode: parent.newest ? Text.NoWrap : Text.Wrap
                        maximumLineCount: 3
                    }
                    // Kleine Zeitleiste der letzten Schnappschüsse.
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        Layout.topMargin: 6
                        visible: (page.snaps.items || []).length > 0
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 1
                            color: Theme.alpha(Theme.accent, 0.3)
                        }
                        Repeater {
                            model: (page.snaps.items || []).slice(0, 10).reverse()
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property int total: Math.min(10, (page.snaps.items || []).length)
                                x: total > 1 ? index * (parent.width - width) / (total - 1) : parent.width - width
                                anchors.verticalCenter: parent.verticalCenter
                                width: modelData.important ? 12 : 9
                                height: width
                                radius: width / 2
                                color: modelData.type === "single" ? Theme.accentBright : Theme.accentDark
                                border.width: 2
                                border.color: Theme.surface
                            }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.navigate(3)
                }
            }
        }

        // ── Aktionen ──
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 16
            ActionButton {
                Layout.fillWidth: true
                enabled: page.idle
                icon: "../assets/install.svg"
                title: "Install"
                subtitle: "Set up Scintilla areas"
                onClicked: page.requestInstall()
            }
            ActionButton {
                Layout.fillWidth: true
                enabled: page.idle
                icon: "../assets/doctor.svg"
                title: "Update"
                subtitle: "Checks, updates, clean up"
                onClicked: page.requestUpdate()
            }
            ActionButton {
                Layout.fillWidth: true
                enabled: page.idle
                icon: "../assets/snapshot.svg"
                title: "Snapshot"
                subtitle: "Save the system state now"
                onClicked: page.requestSnapshot()
            }
        }
    }
}
