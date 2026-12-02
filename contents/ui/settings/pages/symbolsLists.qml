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
    property alias cfg_isMultiMode: modeSwitch.checked
    property alias cfg_showTwoList: showTwoListSwitch.checked
    property alias cfg_sortAlphabetically: sortSwitch.checked
    property alias cfg_showNameAndTicker: nameAndTickerSwitch.checked
    property alias cfg_swapNameAndTicker: swapNameSwitch.checked
    property alias cfg_symbolDisplayMode: symbolDisplayCombo.currentIndex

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
        if (query.trim().length < 1) {
            resultsModel.clear();
            searchHelpText.text = i18n("Enter a search term.");
            return;
        }
        searchHelpText.text = i18n("Searching...");
        resultsModel.clear();
        
        YahooSearch.search(query.trim(), function(results, error) {
            if (error) {
                searchHelpText.text = error.code === "parse"
                    ? i18n("Error parsing search results.")
                    : (error.status > 0 ? i18n("Search failed (HTTP %1).", error.status)
                                        : i18n("Search failed."));
                return;
            }
            if (results.length === 0) {
                searchHelpText.text = i18n("No symbols found.");
                return;
            }
            searchHelpText.text = i18n("Suggestions:");
            for (var i = 0; i < Math.min(results.length, 10); i++)
                resultsModel.append(results[i]);
        });
    }

    ScrollView {
        anchors.fill: parent
        anchors.margins: 20
        contentWidth: availableWidth
        clip: true

        Kirigami.FormLayout {
            width: parent.availableWidth

            Item {
                Kirigami.FormData.isSection: true
                Kirigami.FormData.label: i18n("Lists")
            }

            CheckBox {
                id: modeSwitch
                Kirigami.FormData.label: i18n("Display Mode:")
                text: i18n("Show Multi-Stock List")
            }

            CheckBox {
                id: showTwoListSwitch
                visible: modeSwitch.checked
                Kirigami.FormData.label: i18n("Two List:")
                text: i18n("single-stock on left side and multi-stock on right side")
            }

            TextField {
                id: tickerField
                visible: !modeSwitch.checked
                Kirigami.FormData.label: i18n("Single Ticker:")
                placeholderText: i18n("e.g., AAPL")
            }

            // The list field and its warnings are one form row: the messages stay attached
            // to the field they are about, instead of appearing as a separate section.
            ColumnLayout {
                visible: modeSwitch.checked
                Kirigami.FormData.label: i18n("Ticker List:")
                Layout.fillWidth: true
                spacing: 4

                ScrollView {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 60
                    Layout.maximumHeight: 500

                    TextArea {
                        id: multiListField
                        // Ticker symbols are the same in every language, so the example is not translated.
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
            }

            CheckBox {
                id: sortSwitch
                visible: modeSwitch.checked
                Kirigami.FormData.label: i18n("Sorting:")
                text: i18n("Sort stocks alphabetically")
            }

            CheckBox {
                id: nameAndTickerSwitch
                Kirigami.FormData.label: i18n("Names:")
                text: i18n("Show company name and ticker together, e.g. Apple Inc. (AAPL)")
            }

            CheckBox {
                id: swapNameSwitch
                text: nameAndTickerSwitch.checked
                      ? i18n("Swap the order: ticker symbol first, e.g. AAPL (Apple Inc.)")
                      : i18n("Swap company name and ticker symbol")
            }

            ComboBox {
                id: symbolDisplayCombo
                Kirigami.FormData.label: i18n("Symbol display:")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                model: [
                    i18n("Yahoo Finance symbol, e.g. BRD.RO"),
                    i18n("Symbol only, e.g. BRD"),
                    i18n("Symbol and exchange, e.g. BRD · BVB"),
                    i18n("Symbol and exchange, all markets, e.g. AAPL · NASDAQ")
                ]
            }

            Label {
                Layout.fillWidth: true
                // A long help text must not widen the FormLayout column: preferred 0
                // lets it take the column width set by the controls and wrap there.
                Layout.preferredWidth: 0
                Layout.maximumWidth: Math.max(0, page.width - 40 - symbolDisplayCombo.x)
                text: i18n("The exchange badge is shown for stocks whose Yahoo symbol has an exchange suffix, such as .RO or .DE. The all-markets option also shows it for US stocks (NASDAQ, NYSE, …). The tooltip shows the full symbol, plus the full exchange name when it differs from the badge.")
                color: Kirigami.Theme.disabledTextColor
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            Item {
                Kirigami.FormData.isSection: true
                Kirigami.FormData.label: i18n("Find symbols")
            }

            RowLayout {
                Kirigami.FormData.label: i18n("Search:")
                Layout.fillWidth: true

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
                text: i18n("Type to find symbols and click Search.")
                font.pixelSize: 11
                color: Kirigami.Theme.neutralTextColor
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: resultsModel
                    delegate: RowLayout {
                        Layout.fillWidth: true
                        
                        Label {
                            // StyledText: the bold symbol is ours, the two feed values are escaped.
                            text: "<b>" + TextUtil.escapeHtml(model.symbol) + "</b> - "
                                  + TextUtil.escapeHtml(model.name)
                            textFormat: Text.StyledText
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Button {
                            text: i18nc("@action:button abbreviation for single stock", "SS")
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Add to Single Stock")
                            onClicked: {
                                page.cfg_ticker = model.symbol;
                                page.cfg_isMultiMode = false;
                                searchHelpText.text = i18n("Set %1 as Single Stock.", model.symbol);
                            }
                        }

                        Button {
                            text: i18nc("@action:button abbreviation for multi stock list", "MSL")
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Add to Multi Stock List")
                            onClicked: {
                                var currentList = page.cfg_multiTickers ? page.cfg_multiTickers.trim() : "";
                                if (currentList === "") {
                                    page.cfg_multiTickers = model.symbol;
                                } else {
                                    var arr = currentList.split(",").map(function(s) { return s.trim(); });
                                    if (arr.indexOf(model.symbol) === -1) {
                                        page.cfg_multiTickers = currentList + ", " + model.symbol;
                                    }
                                }
                                page.cfg_isMultiMode = true;
                                searchHelpText.text = i18n("Added %1 to Multi Stock List.", model.symbol);
                            }
                        }
                    }
                }
            }
        }
    }
}
