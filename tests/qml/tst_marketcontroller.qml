import QtQuick
import QtTest
import "../../contents/ui/providers/yahoo/quoteSummary.js" as QuoteSummary

TestCase {
    name: "MarketController"

    // The controller uses the applet's translation function in production; the test
    // harness has no Plasma i18n context, so use the source strings.
    function i18n(text) { return text; }

    function make(extended, keep) {
        var component = Qt.createComponent(Qt.resolvedUrl("../../contents/ui/controllers/MarketController.qml"));
        compare(component.status, Component.Ready, component.errorString());
        var controller = component.createObject(this, {
            "showExtendedHours": extended === undefined ? true : extended,
            "keepExtendedAfterClose": keep === undefined ? true : keep
        });
        verify(controller !== null);
        return controller;
    }

    function meta(regularStart, regularEnd) {
        return {
            currentTradingPeriod: { regular: { start: regularStart, end: regularEnd } },
            hasPrePostMarketData: true,
            regularMarketTime: regularStart + 60,
            instrumentType: "EQUITY"
        };
    }

    function test_openSession() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);
        market.setMarketSession("X", meta(now - 3600, now + 3600));
        compare(market.statusFor("X"), "open");
        compare(market.isMarketClosedFor("X"), false);
        compare(market.awaitingFirstRegularQuote("X"), false);
    }

    function test_awaitingFirstQuoteKeepsPreMarket() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);
        // The regular session started but the quote is still the previous close.
        market.setMarketSession("X", {
            currentTradingPeriod: { regular: { start: now - 60, end: now + 600 } },
            hasPrePostMarketData: true,
            regularMarketTime: 0
        });
        compare(market.statusFor("X"), "open");
        compare(market.awaitingFirstRegularQuote("X"), true);
        market.setLastExtendedData("X", { kind: "pre", time: now - 300, price: "1", change: "+0.1", pct: "+1%" });
        compare(market.extendedQuoteFor("X").kind, "pre");
    }

    function test_closedKeepsLastQuoteWhenAsked() {
        var now = Math.floor(Date.now() / 1000);
        var post = { kind: "post", time: now - 4000, price: "1", change: "+0.1", pct: "+1%" };

        var keep = make(true, true);
        keep.setMarketSession("X", meta(now - 7200, now - 3600));
        keep.setLastExtendedData("X", post);
        compare(keep.statusFor("X"), "closed");
        compare(keep.extendedQuoteFor("X").kind, "post");

        var drop = make(true, false);
        drop.setMarketSession("X", meta(now - 7200, now - 3600));
        drop.setLastExtendedData("X", post);
        compare(drop.extendedQuoteFor("X"), undefined);
    }

    function test_boundaryFor() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);
        var end = now + 3600;
        market.setMarketSession("X", meta(now - 3600, end));
        var boundary = market.boundaryFor("X");
        compare(boundary.kind, "close");
        compare(boundary.at, end);
        compare(market.boundaryFor("missing"), null);
    }

    function test_sessionKeepsTheExchangeOffset() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);
        var session = meta(now - 3600, now + 3600);
        session.gmtoffset = -18000;
        market.setMarketSession("X", session);
        compare(market.marketSessions.X.offset, -18000);
    }

    function test_extendedBoundaryFor() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);

        // The regular session ended an hour ago; the after-hours session ends in an
        // hour, so the card names that end.
        var postEnd = now + 3600;
        market.setMarketSession("X", {
            currentTradingPeriod: {
                regular: { start: now - 7200, end: now - 3600 },
                post: { start: now - 3600, end: postEnd }
            },
            hasPrePostMarketData: true,
            gmtoffset: 0,
            instrumentType: "EQUITY"
        });
        var boundary = market.extendedBoundaryFor("X");
        compare(boundary.kind, "afterHoursEnd");
        compare(boundary.at, postEnd);

        // Closed, with the pre-market still ahead: its open is the extended boundary.
        var preStart = now + 3600;
        market.setMarketSession("Y", {
            currentTradingPeriod: {
                pre: { start: preStart, end: now + 7200 },
                regular: { start: now + 7200, end: now + 10800 }
            },
            hasPrePostMarketData: true,
            gmtoffset: 0,
            instrumentType: "EQUITY"
        });
        boundary = market.extendedBoundaryFor("Y");
        compare(boundary.kind, "preOpen");
        compare(boundary.at, preStart);

        compare(market.extendedBoundaryFor("missing"), null);
    }

    function test_overnightQuote() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);
        market.setMarketSession("X", {
            currentTradingPeriod: { regular: { start: now - 7200, end: now - 3600 } },
            hasPrePostMarketData: true,
            gmtoffset: -18000,
            exchangeTimezoneName: "America/New_York",
            instrumentType: "EQUITY",
            currency: "USD",
            priceHint: 2
        });
        // Force the current overnight window for the test, independent of the wall clock.
        var sessions = Object.assign({}, market.marketSessions);
        sessions.X.overnight = { start: now - 3600, end: now + 3600 };
        market.marketSessions = sessions;
        // v7/finance/quote returns plain numbers with overnightMarketChangePercent
        // already in percent (0.23 means +0.23%).
        market.processOvernightPrice("X", {
            overnightMarketPrice: 55.88,
            overnightMarketTime: now - 60,
            overnightMarketChange: 0.13,
            overnightMarketChangePercent: 0.23,
            regularMarketPrice: 55.75
        });
        compare(market.statusFor("X"), "overnight");
        compare(market.extendedQuoteFor("X").kind, "overnight");
        compare(market.extendedQuoteFor("X").price, "$55.88");
        compare(market.extendedQuoteFor("X").change, "+0.13");
        compare(market.extendedQuoteFor("X").pct, "+0.23%");
        compare(market.extendedBoundaryFor("X").kind, "overnightEnd");

        market.clearExtended();
        compare(market.extendedQuoteFor("X"), undefined);

        // quoteSummary's price module wraps values in { raw } and stores percentages
        // as ratios (0.0063 means +0.63%, not +0.01%).
        market.processOvernightPrice("X", {
            preMarketPrice: { raw: 56.10 },
            preMarketTime: now - 30,
            preMarketChange: { raw: 0.35 },
            preMarketChangePercent: { raw: 0.0063 },
            regularMarketPrice: { raw: 55.75 }
        });
        compare(market.extendedQuoteFor("X").kind, "overnight");
        compare(market.extendedQuoteFor("X").price, "$56.10");
        compare(market.extendedQuoteFor("X").change, "+0.35");
        compare(market.extendedQuoteFor("X").pct, "+0.63%");

        // Even when regularMarketPrice is absent, a { raw } ratio is still scaled to %.
        market.processOvernightPrice("X", {
            preMarketPrice: { raw: 56.10 },
            preMarketTime: now - 20,
            preMarketChange: { raw: 0.35 },
            preMarketChangePercent: { raw: 0.0063 }
        });
        compare(market.extendedQuoteFor("X").pct, "+0.63%");
    }

    function test_clears() {
        var market = make();
        var now = Math.floor(Date.now() / 1000);
        market.setMarketSession("X", meta(now - 3600, now + 3600));
        market.setExtendedData("X", { kind: "pre", time: now });
        market.setLastExtendedData("X", { kind: "pre", time: now });
        market.clearExtended();
        compare(market.extendedData.X, undefined);
        compare(market.lastExtendedData.X, undefined);
        verify(market.hasSession("X"));
    }

    function test_disabled() {
        var market = make(false);
        var now = Math.floor(Date.now() / 1000);
        market.setMarketSession("X", meta(now - 3600, now + 3600));
        market.setLastExtendedData("X", { kind: "post", time: now });
        compare(market.extendedQuoteFor("X"), undefined);
    }

    function test_overnightBatchUrlDeduplicatesAndEncodes() {
        var url = QuoteSummary.overnightQuoteUrl(["AAPL", " aapl ", "BRK-B", "^GSPC"], "tok+1");
        compare(url.indexOf("symbols=AAPL,BRK-B,%5EGSPC&"), 50);
        verify(url.indexOf("&overnightPrice=true&crumb=tok%2B1") > 0);
    }
}
