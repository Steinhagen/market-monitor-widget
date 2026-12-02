import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The card shown when an exchange badge is hovered. The platform tooltip frame cannot
// be styled by an applet, so draw the same CardSurface as the other floating cards:
// rounded corners, a one-pixel border and the applet's theme colours. The long exchange
// name sits in a pill like the tags in the market-data card, on the same row as the
// symbol, so the badge above and the pill are recognisably the same exchange.
Popup {
    id: tooltip

    property var applet
    property Item anchorItem
    property string symbol
    property string exchangeName
    readonly property int contentSpacing: 6

    parent: anchorItem && anchorItem.Window.window ? anchorItem.Window.window.contentItem : null
    width: Math.max(48, Math.min(320,
        Math.ceil(symbolMetrics.advanceWidth)
        + (exchangeName !== "" ? contentSpacing + Math.ceil(exchangeMetrics.advanceWidth) + 12 : 0)
        + 2 * padding + 2,
        parent ? parent.width - 8 : 320))
    padding: 8
    modal: false
    focus: false
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    TextMetrics {
        id: symbolMetrics
        font.pixelSize: 11
        text: tooltip.symbol
    }
    TextMetrics {
        id: exchangeMetrics
        font.pixelSize: 9
        text: tooltip.exchangeName
    }

    // Keep the platform tooltip's timing: a short hover opens the card, leaving the
    // badge closes it quickly enough to avoid flicker at the row's edge.
    Timer {
        id: showTimer
        interval: 500
        onTriggered: tooltip.openCard()
    }
    Timer {
        id: hideTimer
        interval: 120
        onTriggered: tooltip.close()
    }

    function scheduleShow() {
        if (symbol === "" || !anchorItem || !parent) return;
        hideTimer.stop();
        showTimer.restart();
    }

    function scheduleHide() {
        showTimer.stop();
        hideTimer.restart();
    }

    function openCard() {
        if (symbol === "" || !anchorItem || !parent) return;
        positionCard();
        open();
        Qt.callLater(positionCard);
    }

    // Centre the card under the badge; drop above the badge when the widget has no
    // room below, and clamp it inside the window.
    function positionCard() {
        if (!parent || !anchorItem) return;
        var p = anchorItem.mapToItem(parent, 0, 0);
        x = Math.max(4, Math.min(parent.width - width - 4,
                                 Math.round(p.x + (anchorItem.width - width) / 2)));
        var py = Math.round(p.y + anchorItem.height + 6);
        if (py + height > parent.height - 4)
            py = Math.max(4, Math.round(p.y - height - 6));
        y = py;
    }

    onSymbolChanged: if (symbol === "") close()
    onExchangeNameChanged: if (opened) positionCard()
    onOpened: positionCard()
    onWidthChanged: if (opened) positionCard()
    onHeightChanged: if (opened) positionCard()
    onClosed: {
        showTimer.stop();
        hideTimer.stop();
    }

    background: CardSurface {
        id: card
        applet: tooltip.applet
    }
    contentItem: RowLayout {
        width: tooltip.availableWidth
        spacing: tooltip.contentSpacing

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: tooltip.symbol
            color: card.textColor
            font.pixelSize: 11
            textFormat: Text.PlainText
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            visible: tooltip.exchangeName !== ""
            implicitWidth: exchangeLabel.implicitWidth + 12
            implicitHeight: exchangeLabel.implicitHeight + 4
            radius: height / 2
            color: Qt.rgba(card.textColor.r, card.textColor.g, card.textColor.b, 0.06)
            border.width: 1
            border.color: Qt.rgba(card.textColor.r, card.textColor.g, card.textColor.b, 0.12)

            Text {
                id: exchangeLabel
                anchors.centerIn: parent
                text: tooltip.exchangeName
                color: card.mutedTextColor
                font.pixelSize: 9
                textFormat: Text.PlainText
            }
        }
    }
}
