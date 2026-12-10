import QtQuick

// Großer, gefüllter Aktionsknopf mit Symbol, Titel und Untertitel; glüht beim Darüberfahren.
Item {
    id: button
    property url icon
    property string title
    property string subtitle
    property color glow: Theme.accent
    signal clicked

    readonly property bool hovered: mouse.containsMouse && enabled
    implicitHeight: 88
    opacity: enabled ? 1 : 0.45
    scale: mouse.pressed ? 0.98 : (hovered ? 1.02 : 1)
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // Glühen: mehrere weiche Ringe statt Shader, damit es überall gleich aussieht.
    Repeater {
        model: 4
        delegate: Rectangle {
            required property int index
            anchors.fill: parent
            anchors.margins: -(index + 1) * 4
            radius: Theme.radius + (index + 1) * 4
            color: "transparent"
            border.width: 4
            border.color: Theme.alpha(button.glow, 0.16 - index * 0.035)
            opacity: button.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 240 } }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: button.hovered ? Theme.accentBright : Theme.accent }
            GradientStop { position: 1; color: Qt.darker(Theme.accent, button.hovered ? 1.15 : 1.35) }
        }
        border.width: 1
        border.color: Theme.alpha(Theme.accentBright, button.hovered ? 0.9 : 0.4)
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        Image {
            source: button.icon
            width: 52
            height: 52
            sourceSize: Qt.size(104, 104)
            anchors.verticalCenter: parent.verticalCenter
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            OText {
                text: button.title
                color: Theme.base
                font.pixelSize: 18
                font.weight: Font.ExtraBold
            }
            OText {
                text: button.subtitle
                color: Theme.alpha(Theme.base, 0.75)
                font.pixelSize: 12
                font.weight: Font.DemiBold
                width: button.width - 110
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
