import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One of the three display modes on the Symbols & Lists page. The whole card is a
// target for the mouse; the radio button keeps the same choice reachable from the
// keyboard.
Rectangle {
    id: card

    property int mode: 0
    property string title
    property string description
    property bool selected: false
    property bool recommended: false

    signal activated()

    readonly property color accentColor: Kirigami.Theme.highlightColor
    readonly property int cardPadding: Kirigami.Units.smallSpacing + 2

    implicitWidth: content.implicitWidth + cardPadding * 2
    implicitHeight: content.implicitHeight + cardPadding * 2
    radius: Kirigami.Units.gridUnit / 3
    color: selected
        ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.13)
        : Kirigami.Theme.alternateBackgroundColor
    border.width: selected ? 2 : 1
    border.color: selected
        ? accentColor
        : Qt.rgba(Kirigami.Theme.textColor.r,
                  Kirigami.Theme.textColor.g,
                  Kirigami.Theme.textColor.b, 0.16)

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: card.cardPadding
        spacing: Kirigami.Units.smallSpacing

        ModePreview {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 4.8
            mode: card.mode
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                text: card.title
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Rectangle {
                visible: card.recommended
                implicitWidth: recommendedLabel.implicitWidth + Kirigami.Units.smallSpacing * 1.4
                implicitHeight: recommendedLabel.implicitHeight + Kirigami.Units.smallSpacing * 0.5
                radius: height / 2
                color: Qt.rgba(card.accentColor.r, card.accentColor.g, card.accentColor.b, 0.18)

                Label {
                    id: recommendedLabel
                    anchors.centerIn: parent
                    text: i18n("recommended")
                    font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.56)
                    color: card.accentColor
                }
            }

            RadioButton {
                checked: card.selected
                onClicked: card.activated()
                Layout.alignment: Qt.AlignVCenter
            }
        }

        Label {
            text: card.description
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.58)
            color: Kirigami.Theme.disabledTextColor
        }

        Item {
            Layout.fillHeight: true
        }
    }

    TapHandler {
        onTapped: card.activated()
    }
}
