import QtQuick
import QtQuick.Layouts

// Einstellungen von Orbit: Sprache der Oberfläche.
Item {
    id: page

    ColumnLayout {
        x: 28
        y: 28
        width: page.width - 56
        spacing: 18

        PageHeader {
            Layout.fillWidth: true
            title: Lang.tr("Settings")
            subtitle: Lang.tr("Saved in ~/.config/scintilla-orbit/settings.json.")
        }

        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: 156
            CardTitle {
                id: languageTitle
                width: parent.width
                title: Lang.tr("Language")
            }
            Row {
                id: languages
                anchors.top: languageTitle.bottom
                anchors.topMargin: 14
                spacing: 10
                Repeater {
                    model: [{ code: "de", name: "Deutsch" }, { code: "en", name: "English" }]
                    delegate: Chip {
                        required property var modelData
                        width: 180
                        title: modelData.name
                        checked: backend.language === modelData.code
                        onToggled: backend.setLanguage(modelData.code)
                    }
                }
            }
            OText {
                anchors.top: languages.bottom
                anchors.topMargin: 14
                width: parent.width
                text: Lang.tr("Applies right away. The output of the Scintilla scripts stays English.")
                color: Theme.fgMuted
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
        }
    }
}
