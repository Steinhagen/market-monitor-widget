import QtQuick
import QtTest
import "../../contents/ui/settings/portfolio/portfolioQuotes.js" as Quotes

TestCase {
    name: "PortfolioQuotes"

    function test_tickers() {
        var lots = [
            { ticker: " sap " }, { ticker: "TLV" }, { ticker: "SAP" }, { ticker: "" }, {}
        ];
        var list = Quotes.tickers(lots);
        compare(list.length, 2);
        compare(list[0], "SAP");
        compare(list[1], "TLV");
        compare(Quotes.tickers([]).length, 0);
        compare(Quotes.tickers(null).length, 0);
    }

    function test_parse() {
        var reply = {
            chart: { result: [{ meta: {
                regularMarketPrice: 213.45,
                currency: "EUR",
                chartPreviousClose: 212.25,
                regularMarketTime: 1000
            } }] }
        };
        var quote = Quotes.parse(reply);
        compare(quote.price, 213.45);
        compare(quote.currency, "EUR");
        compare(quote.previousClose, 212.25);
        compare(quote.time, 1000);
    }

    function test_parseFxPairWithoutCurrency() {
        // Yahoo omits the currency for some crosses (EURRON=X, EURRSD=X); the portfolio
        // conversion must still know that the quote is in RON.
        var reply = {
            chart: { result: [{ meta: {
                regularMarketPrice: 5.3486,
                currency: "",
                symbol: "EURRON=X",
                instrumentType: "CURRENCY",
                chartPreviousClose: 5.3432,
                regularMarketTime: 2000
            } }] }
        };
        var quote = Quotes.parse(reply);
        compare(quote.currency, "RON");
        compare(quote.price, 5.3486);
        // Other instruments keep Yahoo's field, even when it is missing.
        compare(Quotes.parse({ chart: { result: [{ meta: {
            regularMarketPrice: 10,
            currency: "",
            symbol: "SOMETHING.RO",
            instrumentType: "EQUITY"
        } }] } }).currency, "");
    }

    function test_parseInvalid() {
        compare(Quotes.parse({}), null);
        compare(Quotes.parse({ chart: { result: [{ meta: {} }] } }), null);
        compare(Quotes.parse({ chart: { result: [{ meta: { regularMarketPrice: 0 } }] } }), null);
    }
}
