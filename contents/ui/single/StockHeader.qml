pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The name, exchange badge, market status and the Chart/News switch at the top of the
// single-stock view. The parent supplies the width the name may use.
RowLayout {
    id: header
    property var applet
    property var host
    property real contentWidth: 0
    // Readable, translated exchange names for the badge tooltip.
    property QtObject exchangeNames: ExchangeNames {}
    Layout.fillWidth: true
    spacing: 0

    // Widths for the header cap, available before the layout has widths.
    TextMetrics {
        id: singleArrowMetrics
        font: singleNameText.font
        text: "E"
    }
    // Cap height of the header name, so the direction arrow matches its capitals.
    readonly property real arrowCapHeight: Math.ceil(singleArrowMetrics.tightBoundingRect.height)
    readonly property real arrowWidth: Math.round(arrowCapHeight * 8 / 9)
    TextMetrics {
        id: singleExchangeMetrics
        font.pixelSize: 9
        font.bold: true
        text: applet ? applet.exchangeBadge(applet.singleTicker, applet.singleExchange) : ""
    }

    ColumnLayout {
        id: headerNameColumn
        spacing: 2
        // Never let a stale or too-wide name paint over the status and the
        // Chart/News icons; the elision keeps it inside in normal use.
        clip: true
        Layout.alignment: Qt.AlignLeft | Qt.AlignTop
        // Take the space left of the status, so a long "Name (TICK)"
        // is elided instead of pushing the status out of the card.
        Layout.fillWidth: true
        Layout.minimumWidth: 0

        RowLayout {
            id: singleHeaderNameRow
            Layout.fillWidth: true
            spacing: 5

            readonly property real badgeWidth: singleExchangeBadge.visible
                ? Math.ceil(singleExchangeMetrics.advanceWidth)
                  + Kirigami.Units.smallSpacing * 2 : 0
            // Derive the room from the card, not from this row's own width. A
            // width read back from the layout feeds the elided text into the
            // row's implicit width; when the status line appears the row can
            // then no longer shrink, so the full name is painted over the
            // status and the Chart/News icons. Reserving the status row here
            // keeps the calculation one-way.
            readonly property real nameMaxWidth: Math.max(0, header.contentWidth
                - (headerStatusRow.visible ? headerStatusRow.implicitWidth
                   + headerStatusRow.Layout.leftMargin : 0)
                - Math.max(10, header.arrowWidth)
                - (singleExchangeBadge.visible ? badgeWidth + 4 : 0)
                - spacing * 2)

            DirectionArrow {
                up: applet.isPositive
                neutral: applet.isNeutral
                color: applet.isNeutral ? applet.neutralColor
                                        : (applet.isPositive ? applet.positiveColor
                                                             : applet.negativeColor)
                capHeight: header.arrowCapHeight
                Layout.alignment: Qt.AlignVCenter
            }

            Row {
                id: singleNameGroup
                // The name already carries its own elided width; let the
                // layout shrink the group to it instead of treating the full
                // company name as an unbreakable minimum.
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Text {
                    id: singleNameText
                    FontMetrics { id: singleNameMetrics; font: singleNameText.font }
                    // Use the header width available to the name, not this Text.width:
                    // width depends on implicitWidth, which depends on the text.
                    text: applet.showNameAndTicker
                          ? applet.fitNameAndTicker(applet.singleCompanyName, applet.displayTicker(applet.singleTicker), singleHeaderNameRow.nameMaxWidth, singleNameMetrics)
                          : (applet.swapNameAndTicker ? applet.singleCompanyName : applet.displayTicker(applet.singleTicker))
                    // The name keeps its natural width so the badge follows
                    // it, but never takes room from the status on the right.
                    width: Math.min(implicitWidth, singleHeaderNameRow.nameMaxWidth)
                    color: applet.tickerColor
                    opacity: applet.tickerOpacity / 100.0
                    font.bold: true
                    font.pixelSize: 15
                    font.family: "Arial"
                    // Company names come from the quote feed; never parse them as markup.
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                // Short exchange label, e.g. BVB for BRD.RO, in the same mode as
                // the watchlist. The full exchange name is in the tooltip.
                Rectangle {
                    id: singleExchangeBadge
                    readonly property string label: applet.exchangeBadge(applet.singleTicker, applet.singleExchange)
                    // The full symbol is hidden by the badge mode, so the tooltip
                    // carries it; the long exchange name is added as a pill only
                    // when it says more than the badge already does.
                    readonly property string fullExchangeName: {
                        var local = exchangeNames.fullName(label);
                        return local !== "" ? local : (applet.singleExchangeFull || applet.singleExchange);
                    }
                    readonly property string exchangeName: {
                        var full = fullExchangeName;
                        return full !== "" && full.toUpperCase() !== label.toUpperCase() ? full : "";
                    }
                    visible: label !== ""
                    width: singleHeaderNameRow.badgeWidth
                    height: singleExchangeText.implicitHeight + Kirigami.Units.smallSpacing / 2
                    y: (singleNameGroup.height - height) / 2
                    radius: 3
                    color: Qt.rgba(applet.secondaryTextColor.r, applet.secondaryTextColor.g,
                                   applet.secondaryTextColor.b, 0.12)
                    border.width: 1
                    border.color: Qt.rgba(applet.secondaryTextColor.r, applet.secondaryTextColor.g,
                                          applet.secondaryTextColor.b, 0.35)

                    Text {
                        id: singleExchangeText
                        anchors.centerIn: parent
                        text: singleExchangeBadge.label
                        color: applet.secondaryTextColor
                        font.pixelSize: 9
                        font.bold: true
                        textFormat: Text.PlainText
                        opacity: 0.85
                    }
                    HoverHandler {
                        id: singleExchangeHover
                        onHoveredChanged: {
                            if (hovered) singleExchangeTooltip.scheduleShow();
                            else singleExchangeTooltip.scheduleHide();
                        }
                    }
                    ExchangeTooltip {
                        id: singleExchangeTooltip
                        applet: header.applet
                        anchorItem: singleExchangeBadge
                        symbol: applet.singleTicker ? String(applet.singleTicker).toUpperCase() : ""
                        exchangeName: singleExchangeBadge.exchangeName
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        Text {
            // The first line already carries the company name when name and ticker are shown together.
            visible: !applet.showNameAndTicker
            text: applet.swapNameAndTicker
                  ? applet.displayTicker(applet.singleTicker) : applet.singleCompanyName
            color: applet.secondaryTextColor
            font.pixelSize: 10
            textFormat: Text.PlainText
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Text {
            text: applet.currentStatusText
            color: applet.currentShowingCached ? applet.warningTextColor
                                                  : applet.secondaryTextColor
            font.pixelSize: 9
            textFormat: Text.PlainText
            // Cached values keep their age visible even when the user hid
            // the normal refresh timestamps. The date makes the line longer
            // than the usual time, so it must elide inside the card.
            Layout.fillWidth: true
            elide: Text.ElideRight
            visible: applet.lastUpdated !== ""
                     && (!applet.isMultiMode || applet.currentShowingCached)
                     && (!applet.hideTimestamps || applet.currentShowingCached)
        }
    }

    // The market status and the Chart/News icons share one row, so both are
    // centered on the icons' 20 px height. With the news off the row holds only
    // the status, at the same place as before.
    RowLayout {
        id: headerStatusRow
        Layout.alignment: Qt.AlignRight | Qt.AlignTop
        Layout.leftMargin: 8
        // The 20 px icon buttons are taller than a name line alone. They may overhang
        // the row by a pixel or two, but never make the header taller than before.
        Layout.maximumHeight: headerNameColumn.implicitHeight
        spacing: 10
        // Not bound to marketStatusAnchor.visible: a child reads as hidden while its
        // parent is, so the row could never show again. Without this, an empty row
        // would still keep its margin from the name while the status is hidden.
        visible: host.marketSessionText !== "" || applet.newsAvailable

        // The status (open/closed) doubles as the data-freshness affordance: hovering
        // it shows the card with the widget's polling interval and the quote timestamp,
        // so delayed exchange data is visible without extra chrome.
        Item {
            id: marketStatusAnchor
            Layout.alignment: applet.newsAvailable ? Qt.AlignVCenter : Qt.AlignTop
            implicitWidth: marketStatusRow.implicitWidth
            implicitHeight: marketStatusRow.implicitHeight
            visible: host.marketSessionText !== ""

            RowLayout {
                id: marketStatusRow
                anchors.fill: parent
                spacing: 4

                Rectangle {
                    width: 5
                    height: 5
                    radius: 2.5
                    color: host.marketSessionColor
                    Layout.alignment: Qt.AlignVCenter
                }

                Text {
                    text: host.marketSessionText
                    color: applet.secondaryTextColor
                    font.pixelSize: 9
                    Layout.alignment: Qt.AlignVCenter
                    // Centering the line box puts the x-height center 1 px below
                    // the dot and the icons; this lifts the text by 1 px (the dot
                    // stays centered on the taller cell).
                    Layout.bottomMargin: applet.newsAvailable ? 2 : 0
                }
            }

            HoverHandler {
                id: marketStatusHover
                enabled: host.marketDataAvailable
                onHoveredChanged: {
                    if (hovered)
                        marketStatusPopup.scheduleShow();
                    else
                        marketStatusPopup.scheduleHide();
                }
                // Data can arrive while the pointer is already resting on the status;
                // start the card without requiring the pointer to move away and back.
                onEnabledChanged: {
                    if (enabled && hovered)
                        marketStatusPopup.scheduleShow();
                    else if (!enabled)
                        marketStatusPopup.scheduleHide();
                }
            }
        }

        // Chart / News view selector, at the right edge of the header so it does
        // not move with the length of the name. Hidden (not laid out) when the
        // news is off.
        Row {
            id: viewPaneButtons
            Layout.alignment: Qt.AlignVCenter
            visible: applet.newsAvailable
            spacing: 2

            Repeater {
                model: [
                    { pane: "chart", icon: "office-chart-line", tip: i18nc("@info:tooltip", "Chart") },
                    { pane: "news", icon: "news-subscribe", tip: i18nc("@info:tooltip", "News") }
                ]
                delegate: IconAction {
                    id: paneButton
                    required property var modelData
                    width: 22
                    height: 20
                    applet: header.applet
                    icon: modelData.icon
                    mainText: modelData.tip
                    selected: header.applet.singleViewPane === modelData.pane
                    onClicked: header.applet.singleViewPane = modelData.pane
                }
            }
        }
    }

    // The hover card for the market status. It replaces Plasma's ToolTipArea because
    // only a card drawn by the applet can use the same surface as the analyst cards.
    MarketStatusPopup {
        id: marketStatusPopup
        // Position relative to the card, not the short header row, so the popup can
        // drop below the header without being clamped to the header's own height.
        parent: header.parent
        applet: header.applet
        host: header.host
        anchorItem: marketStatusAnchor
        belowItem: header
    }
}
