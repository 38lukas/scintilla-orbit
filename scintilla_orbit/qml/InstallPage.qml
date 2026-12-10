import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

// Bereiche von Scintilla OS auswählen und scintilla-install in Konsole starten.
Flickable {
    id: page
    property var selected: []
    readonly property bool all: selected.length === 0

    contentHeight: column.implicitHeight + 56
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    // Schaltet einen Bereich an oder aus.
    function toggle(id) {
        const next = selected.slice()
        const at = next.indexOf(id)
        if (at >= 0) next.splice(at, 1); else next.push(id)
        selected = next
    }

    ColumnLayout {
        id: column
        x: 28
        y: 28
        width: page.width - 56
        spacing: 18

        PageHeader {
            Layout.fillWidth: true
            title: "Install"
            subtitle: "Pick the areas to set up. Every area is safe to run again; finished steps are skipped."
        }

        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: grid.implicitHeight + allChip.height + 90
            CardTitle {
                id: areasTitle
                width: parent.width
                title: "Areas"
                extra: page.all ? "all areas, in fixed order" : page.selected.length + " selected"
            }
            Chip {
                id: allChip
                anchors.top: areasTitle.bottom
                anchors.topMargin: 14
                width: 180
                title: "All areas"
                checked: page.all
                onToggled: page.selected = []
            }
            GridLayout {
                id: grid
                anchors.top: allChip.bottom
                anchors.topMargin: 14
                width: parent.width
                columns: width > 820 ? 3 : 2
                rowSpacing: 10
                columnSpacing: 10
                Repeater {
                    model: backend.areas
                    delegate: Chip {
                        required property var modelData
                        Layout.fillWidth: true
                        title: modelData.label
                        detail: modelData.text
                        checked: page.selected.indexOf(modelData.id) >= 0
                        onToggled: page.toggle(modelData.id)
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: 92
            revealDelay: 120
            RowLayout {
                anchors.fill: parent
                spacing: 16
                Column {
                    Layout.fillWidth: true
                    spacing: 4
                    OText {
                        width: parent.width
                        text: "scintilla-install " + (page.all ? "" : page.selected.join(" "))
                        mono: true
                        color: Theme.accentBright
                        font.pixelSize: 14
                    }
                    OText {
                        width: parent.width
                        text: "Opens Konsole. The script offers a git pull first and asks for your password where sudo is needed."
                        color: Theme.fgMuted
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }
                PillButton {
                    kind: "primary"
                    text: page.all ? "Install all" : "Install selected"
                    enabled: backend.actionRunning === ""
                    onClicked: backend.runInstall(page.selected)
                }
            }
        }
    }
}
