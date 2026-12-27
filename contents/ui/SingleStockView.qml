// Delegates (all with required properties) may use the ids of this file, such as
// singleStockRoot and newsPane.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import "single"
import "components"

Rectangle {
    id: singleStockRoot

    property var applet

    // Hover crosshair state for the chart. Coordinates are local to the chart canvas.
    property bool chartHoverActive: false
    property real chartHoverX: 0
    // The chart reserves a small gap above the volume line while the analyst overlay
    // shows markers. The overlay updates this imperatively; a forward id binding was
    // not reliable while the child component was still being created.
    property bool analystMarkersShown: false

    // Background of the selected Chart/News icon, the same tint as a selected chart button.
    readonly property color selectedTint: Qt.rgba(applet.tickerColor.r, applet.tickerColor.g, applet.tickerColor.b, 0.14)
    // News pane: the headlines replace the chart; the cache and the fetch live in main.qml.
    readonly property bool newsMode: applet.newsAvailable && applet.singleViewPane === "news"
    readonly property var newsEntry: applet.newsEntry
    // Distinct sources among the shown headlines, in the order their newest item appears.
    // Other providers (BVB, for example) will add their label to the items they return.
    readonly property var newsSources: {
        var seen = {};
        var sources = [];
        var items = applet.newsItems;
        for (var i = 0; i < items.length; i++) {
            var source = String(items[i].source || "").trim();
            if (source === "" || seen[source]) continue;
            seen[source] = true;
            sources.push(source);
        }
        // A new symbol's headlines arrive one provider at a time, so the buttons start
        // from the sources being queried and only later reflect what actually arrived.
        var pendingEntry = applet.newsEntry;
        if (pendingEntry && pendingEntry.pending === true
                && Array.isArray(pendingEntry.requestedSources)) {
            for (var r = 0; r < pendingEntry.requestedSources.length; r++) {
                var requested = String(pendingEntry.requestedSources[r] || "").trim();
                if (requested === "" || seen[requested]) continue;
                seen[requested] = true;
                sources.push(requested);
            }
        }
        // Yahoo is the primary feed, BVB follows, then Google; unknown providers
        // are alphabetical.
        var order = ["Yahoo", "BVB", "Google"];
        sources.sort(function(a, b) {
            var ia = order.indexOf(a);
            var ib = order.indexOf(b);
            if (ia < 0) ia = order.length;
            if (ib < 0) ib = order.length;
            return ia !== ib ? ia - ib : a.localeCompare(b);
        });
        return sources;
    }
    // "" is All. A selection that is no longer among the sources falls back to All, so a
    // refresh that drops a source never leaves an empty list.
    property string newsSource: ""
    readonly property bool newsFilterRelevant: newsSources.length > 1
    readonly property string newsSourceFilter: newsSources.indexOf(newsSource) >= 0 ? newsSource : ""
    readonly property var newsFilteredItems: {
        var items = applet.newsItems;
        if (newsSourceFilter === "") return items;
        var filtered = [];
        for (var i = 0; i < items.length; i++) {
            if (String(items[i].source || "") === newsSourceFilter) filtered.push(items[i]);
        }
        return filtered;
    }
    // One button per source; All is added only when there is something to choose between.
    readonly property var newsSourceButtons: {
        var sources = newsSources;
        var buttons = [];
        if (sources.length > 1) buttons.push({ source: "", label: i18nc("@item:news source", "All") });
        for (var i = 0; i < sources.length; i++) buttons.push({ source: sources[i], label: sources[i] });
        return buttons;
    }
    readonly property bool newsHasItems: newsFilteredItems.length > 0
    // Centered message instead of the list: loading, nothing found, or no reply at all.
    readonly property string newsStateText: {
        if (newsHasItems) return "";
        if (!newsEntry || newsEntry.pending || (!newsEntry.loaded && !newsEntry.error))
            return i18n("Loading headlines…");
        if (newsEntry.error) return i18n("Headlines unavailable");
        if (applet.newsLanguage === "system")
            return i18n("No headlines in the local language for %1", applet.displayTicker(applet.singleTicker));
        if (applet.newsLanguage === "english")
            return i18n("No English headlines for %1", applet.displayTicker(applet.singleTicker));
        return i18n("No recent headlines for %1", applet.displayTicker(applet.singleTicker));
    }
    // A failed update keeps the headlines that are already shown and says so here.
    readonly property bool newsHeaderWarning: newsEntry !== null && newsEntry.error && newsHasItems
    readonly property string newsHeaderText: {
        if (newsHeaderWarning) return i18n("Could not update headlines");
        if (newsEntry && newsEntry.loaded && newsEntry.time > 0)
            return i18n("Updated %1", applet.newsAge(newsEntry.time / 1000));
        return "";
    }

    // Extended quote and market session for the compact quote block. `extendedQuote`
    // is undefined while the regular session is running or when extended data is off.
    readonly property var extendedQuote: applet.extendedQuote(applet.singleTicker)
    readonly property bool hasExtendedQuote: extendedQuote !== undefined && extendedQuote !== null
    readonly property string marketSession: applet.marketStatusFor(applet.singleTicker)
    // Instruments without extended-hours trading (indices, for example) still report the
    // exchange's pre/post windows, but they are effectively closed during them. The list
    // already uses isMarketClosedFor() for that; the header must agree with it.
    readonly property bool marketClosed: applet.isMarketClosedFor(applet.singleTicker)
    readonly property string marketSessionText: {
        switch (marketSession) {
            case "pre":    return marketClosed
                                  ? i18nc("@item:market session status", "Closed")
                                  : i18nc("@item:market session status", "Pre-market");
            case "open":   return i18nc("@item:market session status", "Open");
            case "post":   return marketClosed
                                  ? i18nc("@item:market session status", "Closed")
                                  : i18nc("@item:market session status", "After-hours");
            case "closed": return i18nc("@item:market session status", "Closed");
            case "overnight": return i18nc("@item:market session status", "Overnight");
            default:       return "";
        }
    }
    readonly property color marketSessionColor: (marketSession === "pre" || marketSession === "post") && !marketClosed
        ? (applet.isLightTheme ? "#b47a12" : "#d9a441")
        : (marketSession === "overnight"
           ? (applet.isLightTheme ? "#5d5db8" : "#bfc0ff")
           : (marketSession === "open" ? applet.positiveColor : applet.secondaryTextColor))
    // The next regular-session boundary: while the market is open the card names the
    // close, otherwise the next open. The time is shown on the user's clock, with
    // today/tomorrow when it is close enough and the weekday name otherwise.
    readonly property var marketBoundary: applet.marketBoundaryFor(applet.singleTicker)
    readonly property string marketSessionHint: {
        var boundary = singleStockRoot.marketBoundary;
        if (!boundary || !(boundary.at > 0)) return "";
        var when = new Date(boundary.at * 1000);
        var time = when.toLocaleTimeString(Qt.locale(), "HH:mm");
        var days = singleStockRoot.localDayOffset(when);
        if (boundary.kind === "close") {
            if (days === 0) return i18nc("@item:market session", "Market closes today at %1", time);
            if (days === 1) return i18nc("@item:market session", "Market closes tomorrow at %1", time);
            return i18nc("@item:market session", "Market closes on %1 at %2",
                         when.toLocaleDateString(Qt.locale(), "dddd"), time);
        }
        if (days === 0) return i18nc("@item:market session", "Market opens today at %1", time);
        if (days === 1) return i18nc("@item:market session", "Market opens tomorrow at %1", time);
        return i18nc("@item:market session", "Market opens on %1 at %2",
                     when.toLocaleDateString(Qt.locale(), "dddd"), time);
    }
    // The extended-session boundary shown beside the regular one: the end of the
    // running after-hours session, or the next pre-market open while the market is
    // closed. Exchanges without extended-hours windows leave it empty.
    readonly property var marketExtendedBoundary: applet.marketExtendedBoundaryFor(applet.singleTicker)
    readonly property string marketExtendedHint: {
        var boundary = singleStockRoot.marketExtendedBoundary;
        if (!boundary || !(boundary.at > 0)) return "";
        var when = new Date(boundary.at * 1000);
        var time = when.toLocaleTimeString(Qt.locale(), "HH:mm");
        var days = singleStockRoot.localDayOffset(when);
        if (boundary.kind === "afterHoursEnd") {
            if (days === 0) return i18nc("@item:market session", "After-hours ends today at %1", time);
            if (days === 1) return i18nc("@item:market session", "After-hours ends tomorrow at %1", time);
            return i18nc("@item:market session", "After-hours ends on %1 at %2",
                         when.toLocaleDateString(Qt.locale(), "dddd"), time);
        }
        if (boundary.kind === "overnightEnd") {
            if (days === 0) return i18nc("@item:market session", "Overnight ends today at %1", time);
            if (days === 1) return i18nc("@item:market session", "Overnight ends tomorrow at %1", time);
            return i18nc("@item:market session", "Overnight ends on %1 at %2",
                         when.toLocaleDateString(Qt.locale(), "dddd"), time);
        }
        if (days === 0) return i18nc("@item:market session", "Pre-market opens today at %1", time);
        if (days === 1) return i18nc("@item:market session", "Pre-market opens tomorrow at %1", time);
        return i18nc("@item:market session", "Pre-market opens on %1 at %2",
                     when.toLocaleDateString(Qt.locale(), "dddd"), time);
    }
    // Whole local days from today to `when` (0 = today, 1 = tomorrow). Comparing local
    // midnights keeps it correct across a daylight-saving change, where a day is not
    // exactly 24 hours long.
    function localDayOffset(when) {
        var now = new Date();
        var today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        var target = new Date(when.getFullYear(), when.getMonth(), when.getDate());
        return Math.round((target.getTime() - today.getTime()) / 86400000);
    }
    readonly property string extendedQuoteLabel: {
        if (!hasExtendedQuote) return "";
        if (extendedQuote.kind === "pre")
            return i18nc("@item:compact quote", "Pre-market").toUpperCase();
        if (extendedQuote.kind === "overnight")
            return i18nc("@item:compact quote", "Overnight").toUpperCase();
        return i18nc("@item:compact quote", "After-hours").toUpperCase();
    }
    readonly property string noExtendedNote: {
        if (hasExtendedQuote || !applet.showExtendedHours || marketSession === "") return "";
        if (marketSession === "open") return "";
        // No extended quote can exist for these instruments, so the note would be noise.
        if (!applet.hasPrePostDataFor(applet.singleTicker)) return "";
        if (marketSession === "pre") return i18n("No pre-market quote");
        if (marketSession === "overnight") return i18n("No overnight quote");
        return i18n("No after-hours quote");
    }

    // Tooltip of the market status in the header. Yahoo Finance does not expose the feed
    // delay per exchange through the chart API, so the quote timestamp is shown next to
    // the widget's own refresh time instead of a hard-coded "15 minutes" that would be
    // wrong for exchanges with real-time data.
    readonly property bool marketDataAvailable: applet.lastUpdated !== ""
                                                 || applet.quoteTimestamp > 0
    // A mutual fund publishes one price per day, so the session has no "first regular
    // quote" to wait for and the last known price is current. An unknown ticker has no
    // price at all: the card shows "—" and the chart explains why.
    readonly property bool waitingForFirstQuote: applet.quoteInvalid
                                                 || (!applet.quoteIsDailyOnly
                                                     && applet.awaitingFirstRegularQuote(applet.singleTicker))
    readonly property string marketDataQuoteTime: {
        // During the opening seconds the regular quote is still the previous close;
        // show the pre-market quote time that is actually on screen instead.
        var timestamp = singleStockRoot.extendedQuote && singleStockRoot.extendedQuote.time
                        ? singleStockRoot.extendedQuote.time : applet.quoteTimestamp;
        if (!(timestamp > 0)) return "";
        return new Date(timestamp * 1000)
            .toLocaleTimeString(Qt.locale(), "HH:mm");
    }
    readonly property string marketDataUpdatedLine: {
        // The cached startup values replace the usual line so their age stays visible.
        if (applet.currentShowingCached) return applet.currentStatusText;
        if (applet.lastUpdated === "") return "";
        return applet.nextUpdate !== ""
            ? i18n("Updated %1 · Next %2", applet.lastUpdated, applet.nextUpdate)
            : i18n("Updated %1", applet.lastUpdated);
    }
    readonly property string marketDataRefreshLabel: i18n("Refresh %1 min", applet.refreshIntervalMinutes)
    // Amber is too bright on a light card and too dim on a dark one; pick a shade
    // that stays readable on the market-status card, whichever surface it uses.
    readonly property color marketDataWarnColor: applet.isLightTheme ? "#8a5a00" : "#e0b25a"
    readonly property color marketDataWarnBackground: Qt.rgba(marketDataWarnColor.r,
                                                               marketDataWarnColor.g,
                                                               marketDataWarnColor.b, 0.10)

    // The 1D chart shows a previous trading session when there is nothing current yet
    // (weekend, holiday, or before the pre-market's first quote). Label it so the older
    // session is not read as today's; the previous close in the legend belongs to it too.
    readonly property string chartSessionNote: {
        if (applet.effectiveChartRange !== "1D") return "";
        if (applet.chartSessionCurrent || !(applet.chartSessionStart > 0)) return "";
        var session = new Date(applet.chartSessionStart * 1000);
        var now = new Date();
        var yesterday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
        if (session.getFullYear() === yesterday.getFullYear()
                && session.getMonth() === yesterday.getMonth()
                && session.getDate() === yesterday.getDate())
            return i18n("Yesterday's session");
        return i18n("Session of %1", session.toLocaleDateString(Qt.locale(), "d MMM"));
    }

    // A recent IPO has no history before its listing day, so the 6 month, 1 year and Max
    // charts are shorter than their range. Say since when the data exists instead of
    // leaving the truncated plot unexplained.
    readonly property string chartListingNote: {
        if (applet.effectiveChartRange === "1D") return "";
        if (!(applet.chartListedSince > 0)) return "";
        var listed = new Date(applet.chartListedSince * 1000);
        return i18n("Listed %1", listed.toLocaleDateString(Qt.locale(), "d MMM yyyy"));
    }

    // Instruments without intraday data (mutual funds) show a month of daily bars; label
    // the chart so those points are not read as a single session.
    readonly property string chartFallbackNote: applet.chartDailyFallback
                                                ? i18n("Daily values, last month") : ""

    // Minimum width of the card. It deliberately comes from the chart controls and a fixed
    // floor, not from contentColumn.implicitWidth: prices, percentages, company names and
    // positions change with the selected ticker and range, and using them made the minimum
    // (and therefore the split between the two desktop columns) move by a few pixels. Text
    // that grows with data no longer widens the card; it keeps its own elision/clipping.
    // Measure both control groups even when one is hidden: the range row alone stays under
    // the floor, while range + style crosses it, so deriving this from the visible row made
    // enabling the style buttons resize the whole applet. The reserved width never moves
    // when an option is toggled.
    readonly property real chartControlsWidth: chartControls.rangeButtonsWidth
                                                + chartControls.styleButtonsWidth
                                                + 2 * chartControls.rowSpacing
    readonly property real minimumContentWidth: Math.max(300, Math.ceil(chartControlsWidth) + 32)
    // Fixed floor, not content-derived: the extended-hours quote row appears and
    // disappears with the session. A moving minimum made Plasma resize the widget
    // when the row changed or when the widget was opened on an empty virtual desktop.
    readonly property real minimumContentHeight: 360
                                                 + (singleOfflineBanner.visible
                                                    ? singleOfflineBanner.implicitHeight + 12 : 0)

    // The Application preset paints its own rounded card; with Plasma the system
    // background shows through and this view stays transparent.
    color: applet.bgColor
    radius: applet.appDrawnSurface ? 22 : 0
    clip: true

    Item {
        id: singleView
        visible: applet.showTwoList || applet.singleTicker.trim() !== ""
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 16
        anchors.bottomMargin: 10

        ColumnLayout {
            id: contentColumn
            anchors.fill: parent
            spacing: 0

            StockHeader {
                id: stockHeader
                applet: singleStockRoot.applet
                host: singleStockRoot
                contentWidth: contentColumn.width
            }

            QuoteBlock {
                id: quoteBlock
                applet: singleStockRoot.applet
                host: singleStockRoot
            }

            OfflineBanner {
                id: singleOfflineBanner
                Layout.fillWidth: true
                Layout.topMargin: 8
                Layout.bottomMargin: 4
                visible: (singleStockRoot.applet.currentShowingCached
                          || singleStockRoot.applet.quoteOffline)
                         && !singleStockRoot.applet.showTwoList
                detail: singleStockRoot.applet.currentShowingCached
                        ? "" : i18n("No current data for %1", singleStockRoot.applet.singleTicker)
                applet: singleStockRoot.applet
            }


            // Data-range selector shown in the chart when enabled in the settings. It uses
            // the same range values as the configuration page, but lets the range be changed
            // without opening the configuration dialog.
            ChartControls {
                id: chartControls
                applet: singleStockRoot.applet
                host: singleStockRoot
                newsPane: newsPane
            }
            Item {
                id: chartArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                // Room for the price scale, the time axis and, when enabled, the volume bars.
                Layout.minimumHeight: 130
                Layout.preferredHeight: 130
                Layout.topMargin: 8
                Layout.bottomMargin: 4

                // While a quote is in flight, and when a reply turns out to have no bars
                // at all (a range an instrument does not support), say so instead of
                // leaving an empty plot that looks like a freeze.
                Text {
                    id: chartStateText
                    anchors.centerIn: parent
                    text: singleStockRoot.applet.quoteInvalid
                          ? i18n("Symbol %1 not found", singleStockRoot.applet.singleTicker)
                          : (singleStockRoot.applet.quoteOffline
                             ? i18n("Offline")
                             : (singleStockRoot.applet.chartNoData
                                ? i18n("No chart data for this range") : i18n("Loading..."))) 
                    color: singleStockRoot.applet.secondaryTextColor
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    width: Math.min(parent.width - 32, 280)
                    visible: !singleStockRoot.newsMode
                             && (!singleStockRoot.applet.chartDataPoints
                                 || singleStockRoot.applet.chartDataPoints.length === 0)
                }

                ChartCanvas {
                    id: singleCanvas
                    anchors.fill: parent
                    visible: !singleStockRoot.newsMode
                             && Array.isArray(singleStockRoot.applet.chartDataPoints)
                             && singleStockRoot.applet.chartDataPoints.length > 0
                    applet: singleStockRoot.applet
                    host: singleStockRoot
                }

                // --- News pane: the headline list replaces the chart. ---
                NewsPane {
                    id: newsPane
                    anchors.fill: parent
                    applet: singleStockRoot.applet
                    active: singleStockRoot.newsMode
                    items: singleStockRoot.newsFilteredItems
                    stateText: singleStockRoot.newsStateText
                    sources: singleStockRoot.newsSources
                }

                // The hover/click area lives inside the chart now. It must not cover the
                // range buttons above the plot.
                MouseArea {
                    id: chartMouseArea
                    anchors.fill: parent
                    visible: !singleStockRoot.newsMode
                    z: 100
                    hoverEnabled: true
                    cursorShape: singleStockRoot.chartHoverActive ? Qt.CrossCursor : Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                    onPositionChanged: (mouse) => {
                        singleStockRoot.chartHoverActive = true;
                        singleStockRoot.chartHoverX = mouse.x;
                    }
                    onExited: singleStockRoot.chartHoverActive = false

                    onClicked: (mouse) => {
                        if (mouse.button === Qt.MiddleButton) {
                            if (applet.performMiddleClick(applet.singleTicker)) {
                                quoteBlock.flicker();
                                timerFullFlicker.restart();
                            }
                        } else if (mouse.button === Qt.RightButton) {
                            chartMenu.popup();
                        }
                    }
                    onDoubleClicked: (mouse) => {
                        if (mouse.button === Qt.LeftButton)
                            applet.performDoubleClick(applet.singleTicker);
                    }

                    Menu {
                        id: chartMenu

                        MenuItem {
                            text: i18n("Open on Yahoo Finance")
                            onTriggered: applet.openYahooQuote(applet.singleTicker)
                        }
                        MenuItem {
                            text: i18n("Refresh")
                            onTriggered: applet.refreshData()
                        }
                    }

                    Timer {
                        id: timerFullFlicker
                        interval: 300
                        onTriggered: {
                            quoteBlock.restorePriceOpacity();
                        }
                    }
                }

                // The marker overlay owns its geometry, shapes and details popup.
                AnalystOverlay {
                    id: analystMarkers
                    anchors.fill: parent
                    z: 110
                    applet: singleStockRoot.applet
                    chartVisible: !singleStockRoot.newsMode

                    onMarkersShownChanged: singleStockRoot.analystMarkersShown = analystMarkers.markersShown
                    Component.onCompleted: singleStockRoot.analystMarkersShown = analystMarkers.markersShown
                }
            }

            // One line for the whole position: all the lots of this ticker added up (shares,
            // average cost, value, total gain, gain over the shown period).
            PositionLine {
                Layout.fillWidth: true
                Layout.topMargin: 3
                // The width comes only from the space in the card, never from the line itself,
                // so choosing the parts by width cannot loop.
                Layout.minimumWidth: 0
                Layout.preferredWidth: 0
                applet: singleStockRoot.applet
                summary: singleStockRoot.applet.showPortfolioMode ? singleStockRoot.applet.portfolioSummary : null
                sym: singleStockRoot.applet.currencySym
                periodLabel: singleStockRoot.applet.chartPeriodLabel
                centered: true
            }
        }
    }


    // ── Chart drawing ────────────────────────────────────────────
    // Settings → Chart selects between:
    //   0 = reference line split at yesterday's close
    //   1 = candlesticks
    // Both use the same right-hand price scale and the same time scale below. The
    // trading-volume strip is optional and works for either style; it only covers the
    // regular session because Yahoo reports no usable pre-market/after-hours volume.

    // Round tick values for a price scale, roughly `targetCount` of them.
}
