import QtQuick
import QtTest
import "../../contents/ui/domain/format.js" as Format
import "../../contents/ui/domain/symbols.js" as Symbols

TestCase {
    name: "Symbols"

    function test_companyName() {
        // A padded vendor short name is replaced by the long name.
        compare(Symbols.companyName({ shortName: "DEUTSCHE LUFTHANSA AG         V",
                                      longName: "Deutsche Lufthansa AG" }, "?"),
                "Deutsche Lufthansa AG");
        compare(Symbols.companyName({ shortName: "Apple Inc." }, "?"), "Apple Inc.");
        compare(Symbols.companyName({ shortName: "  A   B " }, "?"), "A B");
        compare(Symbols.companyName({}, "fallback"), "fallback");
        compare(Symbols.companyName(null, "fallback"), "fallback");
    }

    function test_displayTicker() {
        compare(Symbols.displayTicker("brd.ro", 0), "BRD.RO");
        compare(Symbols.displayTicker("brd.ro", 1), "BRD");
        compare(Symbols.displayTicker("brd.ro", 2), "BRD");
        compare(Symbols.displayTicker("brd.ro", 3), "BRD");
        compare(Symbols.displayTicker("aapl", 1), "AAPL");
    }

    function test_exchangeBadge() {
        compare(Symbols.exchangeBadge("BRD.RO", "BVB", 2), "BVB");
        compare(Symbols.exchangeBadge("BRD.RO", "", 2), "BVB");
        compare(Symbols.exchangeBadge("BRD.RO", "BVB", 1), "");
        // A plain US symbol has no suffix to replace.
        compare(Symbols.exchangeBadge("AAPL", "NASDAQ", 2), "");
        compare(Symbols.exchangeBadge("BRD.RO", "BVB", 3), "BVB");
        compare(Symbols.exchangeBadge("AAPL", "NASDAQ", 3), "NASDAQ");
        compare(Symbols.exchangeBadge("AAPL", "", 3), "");
    }

    function test_nameAndTicker() {
        compare(Symbols.nameAndTicker("Apple Inc.", "AAPL", false, "Loading..."),
                "Apple Inc. (AAPL)");
        compare(Symbols.nameAndTicker("Apple Inc.", "AAPL", true, "Loading..."),
                "AAPL (Apple Inc.)");
        compare(Symbols.nameAndTicker("AAPL", "AAPL", false, "Loading..."), "AAPL");
        compare(Symbols.nameAndTicker("Loading...", "AAPL", false, "Loading..."), "AAPL");
        compare(Symbols.nameAndTicker("", "AAPL", false, "Loading..."), "AAPL");
    }

    function test_quoteCurrency() {
        // Yahoo's own field wins, including the minor-unit codes.
        compare(Symbols.quoteCurrency({ currency: "RON", instrumentType: "CURRENCY" }, "USDRON=X"), "RON");
        compare(Symbols.quoteCurrency({ currency: "GBp", instrumentType: "EQUITY" }, "VOD.L"), "GBp");
        // RON crosses come back with an empty currency; the pair's second leg names it.
        compare(Symbols.quoteCurrency({ currency: "", instrumentType: "CURRENCY" }, "EURRON=X"), "RON");
        compare(Symbols.quoteCurrency({ currency: "", instrumentType: "CURRENCY", symbol: "GBPRON=X" }, ""), "RON");
        compare(Symbols.quoteCurrency({ currency: "null", instrumentType: "CURRENCY" }, "eurron=x"), "RON");
        // A short pair is USD against that currency.
        compare(Symbols.quoteCurrency({ currency: "", instrumentType: "CURRENCY" }, "JPY=X"), "JPY");
        // A ticker ending in "=X" is a pair even when the type is missing or unusual.
        compare(Symbols.quoteCurrency({}, "CHFRON=X"), "RON");
        // Nothing is invented for shares, funds or a symbol that is not a pair.
        compare(Symbols.quoteCurrency({ currency: "", instrumentType: "EQUITY" }, "AAPL"), "");
        compare(Symbols.quoteCurrency({}, ""), "");
        compare(Symbols.quoteCurrency(null, null), "");
        // The code pairs with the label the views put in front of the price.
        compare(Format.currencySymbol(Symbols.quoteCurrency({ currency: "" }, "EURRON=X")), "RON ");
    }

    function test_isValidSymbol() {
        verify(Symbols.isValidSymbol("AAPL"));
        verify(Symbols.isValidSymbol("brd.ro"));
        verify(Symbols.isValidSymbol("  tlv.ro  "));
        verify(Symbols.isValidSymbol("^GSPC"));
        verify(Symbols.isValidSymbol("EURUSD=X"));
        verify(Symbols.isValidSymbol("BRK-B"));
        verify(Symbols.isValidSymbol("M&M.NS"));
        // Anything that could break a request URL, or is not a symbol at all.
        verify(!Symbols.isValidSymbol(""));
        verify(!Symbols.isValidSymbol("A B"));
        verify(!Symbols.isValidSymbol("A/B"));
        verify(!Symbols.isValidSymbol("AAPL;rm -rf /"));
        verify(!Symbols.isValidSymbol('<img src="https://x">'));
        verify(!Symbols.isValidSymbol(new Array(34).join("A")));
    }
}
