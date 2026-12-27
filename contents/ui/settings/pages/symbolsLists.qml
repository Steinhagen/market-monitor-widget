import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "../../core/Text.js" as TextUtil
import "../components/SettingsWindow.js" as ConfigWindow
import "../../providers/yahoo/search.js" as YahooSearch

Item {
    id: page

    Component.onCompleted: {
        ConfigWindow.apply(page, Window.window);
        Qt.callLater(function() { ConfigWindow.apply(page, Window.window); });
        symbolCheckTimer.start();
    }
    Window.onWindowChanged: ConfigWindow.apply(page, Window.window)

    property alias cfg_ticker: tickerField.text
    property alias cfg_multiTickers: multiListField.text
    property bool cfg_isMultiMode
    property bool cfg_showTwoList
    property alias cfg_sortAlphabetically: sortCheck.checked
    property alias cfg_showNameAndTicker: nameCheck.checked
    property alias cfg_swapNameAndTicker: swapCheck.checked
    property int cfg_symbolDisplayMode

    // The stored configuration still uses two booleans, so existing settings,
    // backups and the applet itself keep working unchanged. The page presents them
    // as one three-way choice: chart only, list only, or both side by side.
    readonly property int viewMode: cfg_isMultiMode ? (cfg_showTwoList ? 2 : 1) : 0
    readonly property bool listShown: viewMode > 0

    function setViewMode(mode) {
        if (mode === page.viewMode)
            return;
        page.cfg_isMultiMode = mode !== 0;
        page.cfg_showTwoList = mode === 2;
    }

    // A sample symbol for the small preview on the right. It uses the first list
    // entry (or the single ticker) so the preview reflects what is configured.
    readonly property string sampleTicker: {
        if (page.listShown) {
            var tokens = page.listTokens();
            if (tokens.length > 0)
                return tokens[0];
        }
        var single = String(page.cfg_ticker || "").trim();
        return single !== "" ? single : "TLV.RO";
    }

    function baseSymbol(ticker) {
        var dot = ticker.indexOf(".");
        return dot > 0 ? ticker.substring(0, dot) : ticker;
    }

    function sampleExchange(ticker) {
        var upper = ticker.toUpperCase();
        // Yahoo reports these exchange codes for the main indices.
        if (upper === "^DJI") return "DJI";
        if (upper === "^GSPC") return "SNP";
        if (upper === "^IXIC") return "NIM";
        if (upper === "^RUT") return "WCB";
        if (upper.charAt(0) === "^") return "INDEX";
        if (upper.length > 3 && upper.endsWith(".RO")) return "BVB";
        if (upper.endsWith(".DE")) return "XETRA";
        if (upper.endsWith(".L")) return "LSE";
        if (upper.endsWith(".PA")) return "EPA";
        var dot = upper.lastIndexOf(".");
        if (dot > 0 && dot < upper.length - 1) return upper.substring(dot + 1);
        return "NASDAQ";
    }

    function sampleName() {
        var upper = page.sampleTicker.toUpperCase();
        if (upper === "TLV.RO" || upper === "TLV") return "Banca Transilvania";
        if (upper === "EL.RO" || upper === "EL") return "Electrica";
        if (upper === "AAPL") return "Apple";
        if (upper === "NVDA") return "NVIDIA";
        if (upper === "WINE.RO" || upper === "WINE") return "Purcari";
        if (upper === "^DJI") return "Dow Jones Industrial Average";
        if (upper === "^GSPC") return "S&P 500";
        if (upper === "^IXIC") return "NASDAQ Composite";
        if (upper === "^RUT") return "Russell 2000 Index";
        return i18n("Company");
    }

    // Mirrors how the applet writes the ticker: the full Yahoo symbol in mode 0 and
    // the bare symbol otherwise. The exchange is a separate badge in the widget, so
    // it is returned by sampleBadgeText() instead of being appended here.
    function sampleSymbolText() {
        var ticker = page.sampleTicker;
        if (page.cfg_symbolDisplayMode === 0) return ticker;
        return page.baseSymbol(ticker);
    }

    function sampleBadgeText() {
        if (page.cfg_symbolDisplayMode !== 2 && page.cfg_symbolDisplayMode !== 3)
            return "";
        var ticker = page.sampleTicker;
        // Currency pairs carry no exchange badge in the widget either.
        if (ticker.indexOf("=") >= 0)
            return "";
        var hasSuffix = ticker.indexOf(".") > 0;
        if (page.cfg_symbolDisplayMode === 2 && !hasSuffix)
            return "";
        return page.sampleExchange(ticker);
    }

    function mutedHex() {
        var c = Kirigami.Theme.disabledTextColor;
        function hex(v) {
            var s = Math.round(v * 255).toString(16);
            return s.length < 2 ? "0" + s : s;
        }
        return "#" + hex(c.r) + hex(c.g) + hex(c.b);
    }

    function previewText() {
        var symbol = TextUtil.escapeHtml(page.sampleSymbolText());
        if (!page.cfg_showNameAndTicker)
            return "<b>" + symbol + "</b>";
        var name = TextUtil.escapeHtml(page.sampleName());
        var mutedName = "<font color=\"" + page.mutedHex() + "\">" + name + "</font>";
        return page.cfg_swapNameAndTicker
            ? "<b>" + symbol + "</b> (" + mutedName + ")"
            : mutedName + " (<b>" + symbol + "</b>)";
    }

    function modeHelp() {
        if (page.viewMode === 0)
            return i18n("One symbol, with a large chart. The chart, news and analysts all use it.");
        if (page.viewMode === 1)
            return i18n("All symbols, with price and change. Clicking a row selects it for the panel.");
        return i18n("Chart on the left, list on the right. Needs a wider window; the panel follows the selected row.");
    }

    ListModel {
        id: resultsModel
    }

    // Symbols the Yahoo chart endpoint does not know, and symbols typed more than once.
    // The check runs after a short pause and only marks a token when Yahoo answered 404;
    // a network failure leaves it unmarked, so nothing valid is reported as unknown.
    property var unknownSymbols: []
    property var duplicateSymbols: []
    property var knownSymbols: ({})

    Timer {
        id: symbolCheckTimer
        interval: 700
        repeat: false
        onTriggered: page.revalidateSymbols()
    }

    function listTokens() {
        var out = [];
        String(page.cfg_multiTickers || "").split(",").forEach(function(t) {
            var clean = t.trim();
            if (clean !== "") out.push(clean);
        });
        return out;
    }

    function revalidateSymbols() {
        var tokens = page.listTokens();
        var unique = [];
        var seen = {};
        var duplicates = [];
        for (var i = 0; i < tokens.length; i++) {
            var key = tokens[i].toUpperCase();
            if (seen[key]) {
                if (duplicates.indexOf(tokens[i]) === -1) duplicates.push(tokens[i]);
                continue;
            }
            seen[key] = true;
            unique.push(tokens[i]);
        }
        page.duplicateSymbols = duplicates;

        unique.forEach(function(symbol) {
            var code = symbol.toUpperCase();
            if (page.knownSymbols.hasOwnProperty(code)) return;
            YahooSearch.check(symbol, function(valid, error) {
                // null means the check could not run; try again after the next edit.
                if (valid === null || error) return;
                var copy = {};
                for (var k in page.knownSymbols) {
                    if (page.knownSymbols.hasOwnProperty(k)) copy[k] = page.knownSymbols[k];
                }
                copy[code] = valid;
                page.knownSymbols = copy;
                page.refreshUnknown();
            });
        });
        page.refreshUnknown();
    }

    function refreshUnknown() {
        var unknown = [];
        page.listTokens().forEach(function(symbol) {
            var code = symbol.toUpperCase();
            if (page.knownSymbols[code] === false && unknown.indexOf(symbol) === -1)
                unknown.push(symbol);
        });
        page.unknownSymbols = unknown;
    }

    // Drops the unknown and repeated tokens, keeping the first spelling of each symbol.
    function cleanList() {
        var out = [];
        var seen = {};
        page.listTokens().forEach(function(symbol) {
            var code = symbol.toUpperCase();
            if (seen[code] || page.knownSymbols[code] === false) return;
            seen[code] = true;
            out.push(symbol);
        });
        page.cfg_multiTickers = out.join(", ");
        page.revalidateSymbols();
    }

    function searchSymbols(query) {
        resultsPopup.close();
        if (query.trim().length < 1) {
            resultsModel.clear();
            searchHelpText.text = i18n("Enter a search term.");
            return;
        }
        searchHelpText.text = i18n("Searching...");
        resultsModel.clear();

        YahooSearch.search(query.trim(), function(results, error) {
            if (error) {
                resultsPopup.close();
                searchHelpText.text = error.code === "parse"
                    ? i18n("Error parsing search results.")
                    : (error.status > 0 ? i18n("Search failed (HTTP %1).", error.status)
                                        : i18n("Search failed."));
                return;
            }
            if (results.length === 0) {
                resultsPopup.close();
                searchHelpText.text = i18n("No symbols found.");
                return;
            }
            searchHelpText.text = i18n("Suggestions:");
            for (var i = 0; i < Math.min(results.length, 10); i++)
                resultsModel.append(results[i]);
            resultsPopup.open();
        });
    }

    // Adds the chosen search result to whatever the current mode edits: the chart
    // symbol in Chart mode, the symbol list in List and Both modes.
    function addSearchResult(symbol) {
        if (page.viewMode === 0) {
            page.cfg_ticker = symbol;
            searchHelpText.text = i18n("Set %1 as the chart symbol.", symbol);
        } else {
            var currentList = page.cfg_multiTickers ? page.cfg_multiTickers.trim() : "";
            if (currentList === "") {
                page.cfg_multiTickers = symbol;
            } else {
                var arr = currentList.split(",").map(function(s) { return s.trim(); });
                if (arr.indexOf(symbol) === -1)
                    page.cfg_multiTickers = currentList + ", " + symbol;
            }
            searchHelpText.text = i18n("Added %1 to the list.", symbol);
        }
        resultsPopup.close();
    }

    readonly property int cardPadding: Kirigami.Units.largeSpacing
    readonly property int cardRadius: Kirigami.Units.gridUnit / 3
    readonly property color cardColor: Kirigami.Theme.alternateBackgroundColor
    readonly property color cardBorderColor: Qt.rgba(Kirigami.Theme.textColor.r,
                                                    Kirigami.Theme.textColor.g,
                                                    Kirigami.Theme.textColor.b, 0.16)
    readonly property color mutedTextColor: Kirigami.Theme.disabledTextColor

    ScrollView {
        id: scroll
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing / 2

                Kirigami.Heading {
                    level: 2
                    text: i18n("Symbols & Lists")
                    Layout.fillWidth: true
                }

                Label {
                    text: i18n("Choose what the widget shows and how symbols are written.")
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    color: page.mutedTextColor
                }
            }

            // Display mode: three cards, one choice.
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    ModeCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        mode: 0
                        title: i18n("Chart")
                        description: i18n("One symbol, with a large chart, news and analysts.")
                        selected: page.viewMode === 0
                        onActivated: page.setViewMode(0)
                    }

                    ModeCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        mode: 1
                        title: i18n("List")
                        description: i18n("All symbols, with price and change.")
                        selected: page.viewMode === 1
                        onActivated: page.setViewMode(1)
                    }

                    ModeCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        mode: 2
                        title: i18n("Both")
                        description: i18n("Chart on the left, list on the right; needs a wider window.")
                        recommended: true
                        selected: page.viewMode === 2
                        onActivated: page.setViewMode(2)
                    }
                }

                Label {
                    text: page.modeHelp()
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    color: page.mutedTextColor
                    font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.58)
                }
            }

            // Symbols and how they are written.
            GridLayout {
                Layout.fillWidth: true
                columns: page.width >= 520 ? 2 : 1
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.largeSpacing

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: symbolsLayout.implicitHeight + page.cardPadding * 2
                    radius: page.cardRadius
                    color: page.cardColor
                    border.width: 1
                    border.color: page.cardBorderColor

                    ColumnLayout {
                        id: symbolsLayout
                        anchors.fill: parent
                        anchors.margins: page.cardPadding
                        spacing: Kirigami.Units.smallSpacing

                        Label {
                            text: page.listShown ? i18n("Symbols in the list") : i18n("Symbol in the chart")
                            font.bold: true
                        }

                        Label {
                            text: page.listShown
                                ? i18n("They are shown in List and Both modes.")
                                : i18n("A single symbol; the chart, news and analysts use it.")
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: page.mutedTextColor
                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.58)
                        }

                        TextField {
                            id: tickerField
                            visible: !page.listShown
                            Layout.fillWidth: true
                            placeholderText: i18n("e.g. AAPL")
                        }

                        ScrollView {
                            visible: page.listShown
                            Layout.fillWidth: true
                            Layout.preferredHeight: Kirigami.Units.gridUnit * 4
                            clip: true

                            TextArea {
                                id: multiListField
                                // Ticker symbols are the same in every language.
                                placeholderText: "AAPL, TSLA"
                                wrapMode: TextEdit.Wrap
                                onTextChanged: symbolCheckTimer.restart()
                            }
                        }

                        ColumnLayout {
                            visible: page.unknownSymbols.length > 0 || page.duplicateSymbols.length > 0
                            Layout.fillWidth: true
                            spacing: 0

                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                font.pixelSize: 11
                                color: Kirigami.Theme.neutralTextColor
                                text: {
                                    var parts = [];
                                    if (page.unknownSymbols.length > 0)
                                        parts.push("⚠ " + i18n("Not found on Yahoo Finance: %1", page.unknownSymbols.join(", ")));
                                    if (page.duplicateSymbols.length > 0)
                                        parts.push("⚠ " + i18n("Listed twice: %1", page.duplicateSymbols.join(", ")));
                                    return parts.join("\n");
                                }
                            }

                            Kirigami.LinkButton {
                                text: i18n("Remove them from the list")
                                onClicked: page.cleanList()
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: page.cardBorderColor
                        }

                        Label {
                            text: i18n("Find symbols")
                            font.bold: true
                        }

                        RowLayout {
                            id: searchRow
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            TextField {
                                id: searchField
                                placeholderText: i18n("e.g. Tesla, AAPL...")
                                Layout.fillWidth: true
                                onAccepted: page.searchSymbols(searchField.text)
                                Keys.onReturnPressed: {
                                    event.accepted = true;
                                    page.searchSymbols(searchField.text);
                                }
                                Keys.onEnterPressed: {
                                    event.accepted = true;
                                    page.searchSymbols(searchField.text);
                                }
                            }

                            Button {
                                text: i18n("Search")
                                icon.name: "search"
                                onClicked: page.searchSymbols(searchField.text)
                            }
                        }

                        Label {
                            id: searchHelpText
                            visible: text !== ""
                            font.pixelSize: 11
                            color: Kirigami.Theme.neutralTextColor
                            textFormat: Text.PlainText
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Popup {
                            id: resultsPopup
                            parent: searchRow
                            x: 0
                            y: searchRow.height + 2
                            width: searchRow.width
                            height: Math.min(resultsList.contentHeight + 8, Kirigami.Units.gridUnit * 12)
                            padding: 4
                            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

                            background: Rectangle {
                                color: Kirigami.Theme.backgroundColor
                                border.width: 1
                                border.color: page.cardBorderColor
                                radius: page.cardRadius
                            }

                            contentItem: ListView {
                                id: resultsList
                                model: resultsModel
                                clip: true
                                implicitHeight: contentHeight

                                delegate: ItemDelegate {
                                    width: resultsList.width
                                    onClicked: page.addSearchResult(model.symbol)

                                    contentItem: RowLayout {
                                        spacing: Kirigami.Units.smallSpacing

                                        Label {
                                            text: model.symbol
                                            font.bold: true
                                        }

                                        Label {
                                            text: model.name
                                            color: page.mutedTextColor
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Label {
                                            text: page.viewMode === 0
                                                ? i18n("Use in chart")
                                                : i18n("Add to list")
                                            color: Kirigami.Theme.highlightColor
                                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.55)
                                        }
                                    }
                                }
                            }
                        }

                        CheckBox {
                            id: sortCheck
                            visible: page.listShown
                            text: i18n("Sort symbols alphabetically")
                        }

                        Label {
                            visible: !page.listShown
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: page.mutedTextColor
                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.55)
                            text: i18n("The list and its options are shown only in List and Both modes.")
                        }

                        Label {
                            visible: page.viewMode === 2
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: page.mutedTextColor
                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.55)
                            text: i18n("The width of the list can be changed by dragging the divider between the two columns.")
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: looksLayout.implicitHeight + page.cardPadding * 2
                    radius: page.cardRadius
                    color: page.cardColor
                    border.width: 1
                    border.color: page.cardBorderColor

                    ColumnLayout {
                        id: looksLayout
                        anchors.fill: parent
                        anchors.margins: page.cardPadding
                        spacing: Kirigami.Units.smallSpacing

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            Label {
                                text: page.listShown ? i18n("How a row looks") : i18n("How the header looks")
                                font.bold: true
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Label {
                                text: i18n("example")
                                color: page.mutedTextColor
                                font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.52)
                            }
                        }

                        RowLayout {
                            id: previewRow
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            Layout.bottomMargin: Kirigami.Units.smallSpacing
                            spacing: Kirigami.Units.smallSpacing

                            Label {
                                text: page.previewText()
                                textFormat: Text.StyledText
                                elide: Text.ElideRight
                                Layout.maximumWidth: Math.max(0, previewRow.width - exchangeBadge.implicitWidth - Kirigami.Units.smallSpacing)
                            }

                            Rectangle {
                                id: exchangeBadge
                                visible: page.sampleBadgeText() !== ""
                                implicitWidth: exchangeBadgeText.implicitWidth + 8
                                implicitHeight: exchangeBadgeText.implicitHeight + 2
                                radius: 3
                                color: Qt.rgba(Kirigami.Theme.textColor.r,
                                               Kirigami.Theme.textColor.g,
                                               Kirigami.Theme.textColor.b, 0.10)
                                border.width: 1
                                border.color: Qt.rgba(Kirigami.Theme.textColor.r,
                                                      Kirigami.Theme.textColor.g,
                                                      Kirigami.Theme.textColor.b, 0.35)

                                Label {
                                    id: exchangeBadgeText
                                    anchors.centerIn: parent
                                    text: page.sampleBadgeText()
                                    color: page.mutedTextColor
                                    font.pixelSize: Math.max(7, Math.round(Kirigami.Units.gridUnit * 0.5))
                                    font.bold: true
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: page.cardBorderColor
                        }

                        CheckBox {
                            id: nameCheck
                            text: i18n("Show the company name with the symbol")
                        }

                        CheckBox {
                            id: swapCheck
                            text: i18n("Swap the name and symbol order")
                            enabled: nameCheck.checked
                            opacity: enabled ? 1 : 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: page.cardBorderColor
                        }

                        Label {
                            text: i18n("How the symbol is written")
                            font.bold: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing / 2

                            Repeater {
                                model: [
                                    { example: "TLV.RO", hint: i18n("Full symbol, with the market suffix.") },
                                    { example: "TLV", hint: i18n("Without the market suffix (.RO).") },
                                    { example: "TLV · BVB", hint: i18n("With the exchange, only when the symbol has a suffix (.RO).") },
                                    { example: "AAPL · NASDAQ", hint: i18n("With the exchange for every symbol.") }
                                ]

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Kirigami.Units.smallSpacing

                                    RadioButton {
                                        checked: page.cfg_symbolDisplayMode === index
                                        onClicked: page.cfg_symbolDisplayMode = index
                                        Layout.alignment: Qt.AlignTop
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Label {
                                            text: modelData.example
                                            font.bold: true
                                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.62)
                                        }

                                        Label {
                                            text: modelData.hint
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
                                            color: page.mutedTextColor
                                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.55)
                                        }
                                    }

                                    TapHandler {
                                        onTapped: page.cfg_symbolDisplayMode = index
                                    }
                                }
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: page.mutedTextColor
                            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.55)
                            text: page.listShown
                                ? i18n("The choice shows in the list, the panel and the header.")
                                : i18n("The choice shows in the panel and the header.")
                        }
                    }
                }
            }
        }
    }
}
