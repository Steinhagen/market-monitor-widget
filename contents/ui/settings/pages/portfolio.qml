import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "../portfolio"
import "../../domain/currencies.js" as Currency
import "../components/SettingsWindow.js" as ConfigWindow
import "../portfolio/portfolioModel.js" as PortfolioModel
import "../portfolio/portfolioValuation.js" as PortfolioValuation

Item {
    id: page

    Window.onWindowChanged: ConfigWindow.apply(page, Window.window)

    property alias cfg_showPortfolioMode: portfolioModeSwitch.checked
    property string cfg_portfolioData
    // Currency the whole portfolio is summarised in. Each lot keeps its own currency; this
    // is the common currency used when positions in different currencies are added up.
    property string cfg_portfolioCurrency: "USD"
    // Follows the widget's "Format stock price with commas" setting so amounts read the
    // same here as they do in the widget. Defaults to on when no value is supplied.
    property bool cfg_formatPrices: true

    // Every purchase is kept as its own lot (same ticker can appear more than once, e.g.
    // bought at different prices on different dates). The widget shows each lot's own
    // profit/loss separately rather than blending them into one average.
    property var portfolioList: []
    // Lots after applying the search field. `_index` points back into portfolioList so
    // Edit/Remove still address the original lot.
    property var filteredLots: []
    property string lotSearch: ""
    readonly property alias quoteData: portfolioQuotes.data
    readonly property alias quotesLoading: portfolioQuotes.loading
    readonly property alias quotesError: portfolioQuotes.error

    PortfolioQuotes {
        id: portfolioQuotes
    }
    property string lotSortKey: ""
    property bool lotSortAscending: true

    readonly property var totals: page.portfolioTotals()
    readonly property bool compactLayout: page.width < 1000

    // The Value and Gain columns grow with their contents. Four-digit amounts in a
    // currency with a code symbol (for example "RON 13,234.78") are wider than the
    // fixed 70 px Value column, so its left-elide hid the currency symbol. The
    // minimums keep the header labels readable while quotes are still loading.
    readonly property real widestValueWidth: {
        var widest = 0;
        var lots = page.filteredLots || [];
        for (var i = 0; i < lots.length; i++)
            widest = Math.max(widest, valueFontMetrics.advanceWidth(page.lotValueText(lots[i])));
        return widest;
    }
    readonly property real widestGainWidth: {
        var widest = 0;
        var lots = page.filteredLots || [];
        for (var i = 0; i < lots.length; i++) {
            widest = Math.max(widest, gainFontMetrics.advanceWidth(page.lotGainText(lots[i])));
            widest = Math.max(widest, gainFontMetrics.advanceWidth(page.lotGainPercentText(lots[i])));
        }
        return widest;
    }
    readonly property real desiredValueWidth: Math.max(70, Math.ceil(page.widestValueWidth)
                                                       + Kirigami.Units.smallSpacing * 2)
    readonly property real desiredGainWidth: Math.max(100, Math.ceil(page.widestGainWidth)
                                                      + Kirigami.Units.smallSpacing * 2)
    // Everything in the row except the flexible symbol column and the two money
    // columns: shares, average cost, currency, date and the options button.
    readonly property real tableBaseWidth: 45 + 65 + 45 + 100 + 45
    // The money columns may take the room the symbol column leaves above its own
    // 80 px minimum. In a very narrow window they fall back to eliding instead of
    // pushing the options button out of the table.
    readonly property real moneyColumnsBudget: Math.max(170, pageScroll.availableWidth
        - page.tableBaseWidth - 80 - Kirigami.Units.smallSpacing * 9)
    readonly property real tableValueWidth: Math.min(page.desiredValueWidth,
                                                     Math.max(70, page.moneyColumnsBudget - 100))
    readonly property real tableGainWidth: Math.min(page.desiredGainWidth,
                                                    Math.max(100, page.moneyColumnsBudget - page.tableValueWidth))
    readonly property real tableFixedWidth: page.tableBaseWidth + page.tableValueWidth + page.tableGainWidth
    // The flexible symbol column takes exactly what the fixed columns, the money
    // columns and the nine gaps leave, so the Options column ends at the table's
    // right edge. An extra gridUnit * 3 used to be reserved here and nothing
    // consumed it, which left that much empty space after the row menu.
    readonly property real tableSymbolWidth: Math.max(80, pageScroll.availableWidth
        - tableFixedWidth - Kirigami.Units.smallSpacing * 9)

    // Metrics matching the amount labels, so the columns can be sized from the
    // actual formatted strings rather than from a guess at their length.
    FontMetrics {
        id: valueFontMetrics
        font: Kirigami.Theme.defaultFont
    }
    FontMetrics {
        id: gainFontMetrics
        font: Kirigami.Theme.defaultFont
    }

    readonly property int totalShares: {
        var total = 0;
        for (var i = 0; i < page.portfolioList.length; i++)
            total += Number(page.portfolioList[i].shares) || 0;
        return total;
    }

    // The portfolio-currency picker is filled after the config value is known, so the
    // index changes that happen while it is being initialised must not write the config.
    property bool currencyPickerReady: false

    function currencyIndex(code) {
        var wanted = Currency.major(code) || "USD";
        for (var i = 0; i < Currency.LIST.length; i++) {
            if (Currency.LIST[i].code === wanted) return i;
        }
        return 0; // USD is first
    }

    // The code for a picker position. Deriving it from the index (rather than from
    // currentText) avoids the moment when the text still belongs to the old item.
    function currencyCodeAt(index) {
        if (index < 0 || index >= Currency.LIST.length) return "USD";
        return Currency.LIST[index].code;
    }

    Component.onCompleted: {
        ConfigWindow.apply(page, Window.window);
        Qt.callLater(function() { ConfigWindow.apply(page, Window.window); });
        page.refreshPortfolioList();
        portfolioCurrencyCombo.currentIndex = page.currencyIndex(page.cfg_portfolioCurrency);
        page.currencyPickerReady = true;
        page.refreshQuotes();
    }

    // If the setting is changed from outside the picker (for example when the config
    // framework loads the value), keep the picker in step.
    onCfg_portfolioCurrencyChanged: {
        if (page.currencyPickerReady && portfolioCurrencyCombo) {
            var idx = page.currencyIndex(page.cfg_portfolioCurrency);
            if (portfolioCurrencyCombo.currentIndex !== idx)
                portfolioCurrencyCombo.currentIndex = idx;
        }
    }

    onCfg_portfolioDataChanged: {
        page.refreshPortfolioList();
        page.refreshQuotes();
    }

    onQuoteDataChanged: page.updateFilteredLots()

    function safeParsePortfolio(data) { return PortfolioModel.parse(data); }

    // Parses a price typed with either "." or "," as the decimal separator, regardless of
    // the system locale (avoids the DoubleValidator/parseFloat locale mismatch where a
    // locale using "," for decimals gets silently truncated by JS's locale-independent parseFloat).
    function parseLocaleNumber(text) { return PortfolioModel.parseLocaleNumber(text); }

    function refreshPortfolioList() {
        page.portfolioList = page.safeParsePortfolio(page.cfg_portfolioData);
        page.updateFilteredLots();
    }

    function updateFilteredLots() {
        var result = PortfolioModel.filterLots(page.portfolioList, page.lotSearch);
        if (page.lotSortKey !== "")
            result.sort(function(a, b) {
                return PortfolioModel.compareLots(a, b, page.lotSortKey,
                                                  page.lotSortAscending, page.lotMarketData);
            });
        page.filteredLots = result;
    }

    // Position in portfolioList of the lot currently loaded into the form for editing,
    // or -1 when the form is adding a new lot.
    property int editingIndex: -1

    // Purchase date of the lot in the form. Today unless another day is picked.

    // Stored at local noon so the calendar day survives the UTC conversion of
    // toISOString() in any time zone.
    function dateToIso(d) {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 12, 0, 0).toISOString();
    }

    function clearForm() {
        lotEditor.resetFields();
        page.editingIndex = -1;
    }

    // Opens the empty add-lot dialog.
    function openAddLot() {
        page.clearForm();
        lotEditor.open();
    }

    function addLot() {
        if (lotEditor.ticker.trim() === "" || lotEditor.shares <= 0) {
            lotEditor.formError = i18n("Enter a ticker and a number of shares greater than zero.");
            return;
        }
        lotEditor.formError = "";
        var portfolio = page.safeParsePortfolio(page.cfg_portfolioData);
        var lot = {
            ticker: lotEditor.ticker.trim().toUpperCase(),
            shares: lotEditor.shares,
            averageCost: page.parseLocaleNumber(lotEditor.costText) || 0,
            currency: page.currencyCodeAt(lotEditor.currencyIndex),
            addedDate: page.dateToIso(lotEditor.purchaseDate)
        };
        // Optional free text, e.g. which broker/account the shares are held at.
        var details = lotEditor.details.trim();
        if (details !== "") lot.details = details;
        if (page.editingIndex >= 0 && page.editingIndex < portfolio.length) {
            portfolio[page.editingIndex] = lot;
        } else {
            portfolio.push(lot);
        }
        page.cfg_portfolioData = JSON.stringify(portfolio);
        page.refreshPortfolioList();
        page.clearForm();
        lotEditor.close();
    }

    // Loads a lot (by its position in portfolioList) into the form so it can be changed.
    function editLot(index) {
        var lot = page.portfolioList[index];
        if (!lot) return;
        lotEditor.load(lot, page.currencyIndex(lot.currency || "USD"));
        page.editingIndex = index;
        lotEditor.open();
    }

    // Removes a single lot by its position in portfolioList (not by ticker, since a ticker
    // can have several lots).
    function removeLot(index) {
        var portfolio = page.safeParsePortfolio(page.cfg_portfolioData);
        portfolio.splice(index, 1);
        page.cfg_portfolioData = JSON.stringify(portfolio);
        page.refreshPortfolioList();
        // Keep the edit form pointing at the same lot, or drop it if that lot was removed.
        if (page.editingIndex === index) page.clearForm();
        else if (page.editingIndex > index) page.editingIndex--;
    }

    // Quotes for the lots. The configuration page is not the applet's data model, so it
    // fetches the current price for each unique ticker to show the value and the gain.
    // Quotes for the lots: the configuration page is not the applet's data model, so
    // each unique ticker is fetched to show the value and gain.
    function refreshQuotes() {
        portfolioQuotes.refresh(page.portfolioList);
    }


    function quoteFor(ticker) {
        return page.quoteData[String(ticker || "").trim().toUpperCase()] || null;
    }

    // Cached exchange rates for the valuation; empty until the applet has any.
    readonly property var exchangeRates: {
        if (typeof plasmoid === "undefined" || !plasmoid.configuration) return ({});
        try {
            var cached = JSON.parse(plasmoid.configuration.exchangeRates || "{}");
            return (cached && cached.rates) ? cached.rates : ({});
        } catch (e) {
            return ({});
        }
    }

    function convertMoney(amount, from, to) {
        return PortfolioValuation.convert(amount, from, to, page.exchangeRates);
    }

    // Returns the current value and gain for one lot in that lot's own currency.
    function lotMarketData(lot) {
        return PortfolioValuation.lotMarketData(lot, page.quoteFor(lot.ticker), page.exchangeRates);
    }

    // Formats an amount with two decimals and, when the widget's "format prices with
    // commas" setting is on, groups the thousands: 325183.75 -> "325,183.75".
    function formatNumber(amount) {
        return PortfolioModel.formatNumber(amount, page.cfg_formatPrices);
    }

    function moneyText(currency, amount) {
        return PortfolioModel.moneyText(currency, amount, page.cfg_formatPrices);
    }

    function lotValueText(lot) {
        var market = page.lotMarketData(lot);
        return market ? page.moneyText(market.currency, market.value) : "—";
    }

    function lotGainText(lot) {
        var market = page.lotMarketData(lot);
        if (!market) return "—";
        return (market.gain >= 0 ? "+" : "-")
               + page.moneyText(market.currency, Math.abs(market.gain));
    }

    function lotGainPercentText(lot) {
        var market = page.lotMarketData(lot);
        if (!market) return "";
        return (market.percent >= 0 ? "+" : "") + Number(market.percent).toFixed(2) + "%";
    }



    function sortIndicator(key) {
        return page.lotSortKey === key ? (page.lotSortAscending ? " ▲" : " ▼") : "";
    }

    function sortValue(lot, key) {
        return PortfolioModel.sortValue(lot, key, page.lotMarketData);
    }

    function compareLots(a, b) {
        return PortfolioModel.compareLots(a, b, page.lotSortKey, page.lotSortAscending,
                                          page.lotMarketData);
    }

    function toggleSort(key) {
        if (page.lotSortKey === key) page.lotSortAscending = !page.lotSortAscending;
        else {
            page.lotSortKey = key;
            page.lotSortAscending = true;
        }
        page.updateFilteredLots();
    }

    // Totals for the summary line, in the configured portfolio currency.
    function portfolioTotals() {
        return PortfolioValuation.totals(page.portfolioList, page.quoteData,
                                         page.cfg_portfolioCurrency, page.exchangeRates);
    }

    function summaryMoney(value) {
        return value === null ? "—" : page.moneyText(page.totals.currency, value);
    }

    function summaryPercent(value) {
        if (value === null) return "";
        return (value >= 0 ? "+" : "") + Number(value).toFixed(2) + "%";
    }
    function lotSubline(lot) {
        var parts = [];
        if (lot.details) parts.push(String(lot.details));
        var date = page.formatLotDate(lot.addedDate);
        if (date !== "") parts.push(date);
        return parts.join(" · ");
    }

    function formatLotDate(value) {
        if (!value) return "";
        var d = new Date(value);
        if (isNaN(d.getTime())) return "";
        return Qt.formatDate(d, "dd MMM yyyy");
    }

    ScrollView {
        id: pageScroll
        anchors.fill: parent
        anchors.margins: 20
        // Follow the width left after the vertical scrollbar, so the page never grows
        // past the viewport and a horizontal scrollbar never appears. Binding to the
        // ScrollView's own width would leave the content wider by the scrollbar width
        // as soon as the list is long enough to scroll.
        contentWidth: pageScroll.availableWidth
        clip: true

        ColumnLayout {
            width: pageScroll.availableWidth
            spacing: Kirigami.Units.largeSpacing

            // ------------------------------------------------------------------
            // Portfolio-wide settings. Kept inline so changing the base currency
            // or the profit/loss mode takes one click, with the scope spelled out.
            // ------------------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: scopeRow.implicitHeight + Kirigami.Units.largeSpacing * 2
                color: Kirigami.Theme.alternateBackgroundColor
                radius: Kirigami.Units.smallSpacing
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                      Kirigami.Theme.textColor.b, 0.16)

                GridLayout {
                    id: scopeRow
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.largeSpacing
                    columns: page.compactLayout ? 1 : 2
                    columnSpacing: Kirigami.Units.largeSpacing
                    rowSpacing: Kirigami.Units.smallSpacing

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Label {
                            text: i18n("Settings for the whole portfolio")
                            font.bold: true
                            font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.1)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Label {
                            text: i18n("Applies to every symbol and lot; it does not depend on the selected lot.")
                            color: Kirigami.Theme.disabledTextColor
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Layout.alignment: page.compactLayout
                                          ? (Qt.AlignLeft | Qt.AlignVCenter)
                                          : (Qt.AlignRight | Qt.AlignVCenter)

                        CheckBox {
                            id: portfolioModeSwitch
                            text: i18n("Show gain/loss in the widget")
                            Layout.alignment: Qt.AlignVCenter
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Shows the gain/loss summary on the widget's main panel. The lot table always shows values and gains.")
                        }

                        Label {
                            text: i18n("Base currency")
                            color: Kirigami.Theme.disabledTextColor
                            font.pixelSize: 10
                        }

                        ComboBox {
                            id: portfolioCurrencyCombo
                            model: Currency.LABELS
                            Layout.preferredWidth: Kirigami.Units.gridUnit * (page.compactLayout ? 12 : 18)
                            onCurrentIndexChanged: {
                                if (page.currencyPickerReady && currentIndex >= 0)
                                    page.cfg_portfolioCurrency = page.currencyCodeAt(currentIndex);
                            }
                        }

                        ToolButton {
                            icon.name: "help-about"
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: helpDialog.open()
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("About portfolio tracking")
                        }
                    }
                }
            }
            // Overall portfolio summary: the same figures the widget leads with, in the
            // configured base currency, including today's move.
            PortfolioTotals {
                totals: page.totals
                compactLayout: page.compactLayout
                moneyText: function(value) { return page.summaryMoney(value); }
                percentText: function(value) { return page.summaryPercent(value); }
            }

            // Lots: title, Add, refresh and search on one row. The search field takes
            // the remaining width, so it cannot push the primary action out.
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: pageScroll.availableWidth
                spacing: Kirigami.Units.smallSpacing

                ColumnLayout {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 9
                    Layout.minimumWidth: 0
                    spacing: 1

                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: i18n("Lots")
                        font.bold: true
                        font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.1)
                    }

                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: i18np("%1 lot", "%1 lots", page.portfolioList.length)
                              + " · " + i18np("%1 share", "%1 shares", page.totalShares)
                        color: Kirigami.Theme.disabledTextColor
                        font.pixelSize: 10
                    }
                }

                Button {
                    text: i18n("Add Lot")
                    icon.name: "list-add"
                    highlighted: true
                    onClicked: page.openAddLot()
                }

                ToolButton {
                    icon.name: "view-refresh"
                    enabled: !page.quotesLoading
                    onClicked: page.refreshQuotes()
                    ToolTip.visible: hovered
                    ToolTip.text: i18n("Refresh quotes")
                }

                TextField {
                    id: lotSearchField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 80
                    placeholderText: i18n("Search symbol or details…")
                    onTextChanged: {
                        page.lotSearch = text;
                        page.updateFilteredLots();
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.maximumWidth: pageScroll.availableWidth
                clip: true
                implicitHeight: tableColumn.implicitHeight
                color: Kirigami.Theme.alternateBackgroundColor
                radius: Kirigami.Units.smallSpacing
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                      Kirigami.Theme.textColor.b, 0.16)

                ColumnLayout {
                    id: tableColumn
                    width: parent.width
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.smallSpacing
                        Layout.rightMargin: Kirigami.Units.smallSpacing
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        Item {
                            Layout.preferredWidth: page.tableSymbolWidth
                            Layout.minimumWidth: page.tableSymbolWidth
                            Layout.maximumWidth: page.tableSymbolWidth
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Symbol") + page.sortIndicator("symbol")
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("symbol")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: 45
                            Layout.minimumWidth: 45
                            Layout.maximumWidth: 45
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Shares") + page.sortIndicator("shares")
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("shares")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: 65
                            Layout.minimumWidth: 65
                            Layout.maximumWidth: 65
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Average cost") + page.sortIndicator("averageCost")
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("averageCost")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: 45
                            Layout.minimumWidth: 45
                            Layout.maximumWidth: 45
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Currency") + page.sortIndicator("currency")
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("currency")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: 100
                            Layout.minimumWidth: 100
                            Layout.maximumWidth: 100
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Date") + page.sortIndicator("date")
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("date")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: page.tableValueWidth
                            Layout.minimumWidth: page.tableValueWidth
                            Layout.maximumWidth: page.tableValueWidth
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Value") + page.sortIndicator("value")
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("value")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: page.tableGainWidth
                            Layout.minimumWidth: page.tableGainWidth
                            Layout.maximumWidth: page.tableGainWidth
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Gain") + page.sortIndicator("gain")
                                horizontalAlignment: Text.AlignRight
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleSort("gain")
                                ToolTip.visible: containsMouse
                                ToolTip.text: i18n("Click to sort")
                            }
                        }
                        Item {
                            Layout.preferredWidth: 45
                            Layout.minimumWidth: 45
                            Layout.maximumWidth: 45
                            Layout.preferredHeight: 18
                            Label {
                                anchors.fill: parent
                                text: i18n("Options")
                                horizontalAlignment: Text.AlignHCenter
                                font.pixelSize: 9
                                font.bold: true
                                opacity: 0.6
                                elide: Text.ElideRight
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                       Kirigami.Theme.textColor.b, 0.14)
                    }

                    Repeater {
                        model: page.filteredLots

                        delegate: PortfolioRow {
                            host: page
                            lot: modelData
                        }
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.portfolioList.length === 0
                spacing: Kirigami.Units.smallSpacing

                Label {
                    text: i18n("No holdings added yet.")
                    color: Kirigami.Theme.disabledTextColor
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            Label {
                Layout.fillWidth: true
                visible: page.portfolioList.length > 0 && page.filteredLots.length === 0
                text: i18n("No lots match the search.")
                color: Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignHCenter
            }

            Label {
                Layout.fillWidth: true
                text: i18n("Use the Import / Export page to back up or restore the portfolio and watchlist.")
                color: Kirigami.Theme.disabledTextColor
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }
    }

    // ----------------------------------------------------------------------
    // Add / edit lot dialog. The table stays the primary surface.
    // ----------------------------------------------------------------------
    LotEditor {
        id: lotEditor
        hostWidth: page.width
        editing: page.editingIndex >= 0
        onClosedByUser: page.editingIndex = -1
        onSaveRequested: page.addLot()
    }

    // ----------------------------------------------------------------------
    // Help: the longer explanations live here instead of cluttering the page.
    // ----------------------------------------------------------------------
    Dialog {
        id: helpDialog
        title: i18n("About portfolio tracking")
        modal: true
        width: Math.max(360, Math.min(520, page.width - Kirigami.Units.largeSpacing * 2))

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.smallSpacing

            Label {
                Layout.fillWidth: true
                text: i18n("Each purchase is its own lot — buying more of the same ticker at a different price adds a new lot instead of overwriting the old one.")
                wrapMode: Text.WordWrap
                font.pixelSize: 10
                opacity: 0.75
            }

            Label {
                Layout.fillWidth: true
                text: i18n("The average cost is in the lot's currency (USD by default). Exchange rates for all currencies are downloaded once a day and used to show portfolio totals in the portfolio currency. For markets quoted in pence or cents (e.g. London), enter the cost in the major currency (GBP, ZAR).")
                wrapMode: Text.WordWrap
                font.pixelSize: 10
                opacity: 0.75
            }

            Label {
                Layout.fillWidth: true
                text: {
                    if (typeof plasmoid === "undefined" || !plasmoid.configuration)
                        return i18n("Exchange rates are downloaded once a day.");
                    var ts = Number(plasmoid.configuration.exchangeRatesUpdated);
                    if (!(ts > 0))
                        return i18n("Exchange rates: not downloaded yet.");
                    return i18n("Exchange rates: updated %1",
                                Qt.formatDateTime(new Date(ts * 1000), "dd MMM yyyy HH:mm"));
                }
                wrapMode: Text.WordWrap
                font.pixelSize: 10
                opacity: 0.75
            }

            Label {
                Layout.fillWidth: true
                text: i18n("Use the Import / Export page to back up or restore the portfolio and watchlist.")
                wrapMode: Text.WordWrap
                font.pixelSize: 10
                opacity: 0.75
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing

                Item { Layout.fillWidth: true }

                Button {
                    text: i18n("Close")
                    onClicked: helpDialog.close()
                }
            }
        }
    }
}
