import QtQuick
import "../domain/chart.js" as Chart
import "../domain/format.js" as Format
import "../domain/sessions.js" as Sessions
import "../domain/symbols.js" as Symbols
import "../providers/yahoo/chart.js" as YahooChart
import "../providers/yahoo/quoteSummary.js" as QuoteSummary

// Pre-market and after-hours state for every requested symbol: the latest quote, the
// trading periods from the quote metadata, and the clock that keeps the open/closed
// state fresh. The quote workflows call setSession()/processExtendedData() as replies
// arrive; the views read the status through the small functions below.
Item {
    id: market

    // Owned by the app and bound to the configuration.
    property bool showExtendedHours: false
    property bool keepExtendedAfterClose: true
    property int priceDecimals: -1
    property bool formatPrices: true

    // Latest pre/post quote per symbol, as { kind, label, time, price, change, pct, isPos }.
    property var extendedData: ({})
    // Last extended quote seen, kept so it can still be shown after the session ends.
    property var lastExtendedData: ({})
    // Yahoo's quote snapshot has a separate overnightMarket* quote (Blue Ocean ATS).
    property var overnightData: ({})
    property var lastOvernightData: ({})
    // Trading sessions from the latest quote metadata, per symbol.
    property var marketSessions: ({})
    // Bumped once a minute so callers re-evaluate when a session boundary passes.
    property int marketClock: 0
    // Symbols queued for the next batched overnight quote request.
    property var pendingOvernightSymbols: []

    function setExtendedData(symbol, entry) {
        var copy = Object.assign({}, extendedData);
        if (entry) copy[symbol] = entry;
        else delete copy[symbol];
        extendedData = copy;
    }

    function setLastExtendedData(symbol, entry) {
        var copy = Object.assign({}, lastExtendedData);
        if (entry) copy[symbol] = entry;
        else delete copy[symbol];
        lastExtendedData = copy;
    }

    function setOvernightData(symbol, entry) {
        var copy = Object.assign({}, overnightData);
        if (entry) copy[symbol] = entry;
        else delete copy[symbol];
        overnightData = copy;
    }

    function setLastOvernightData(symbol, entry) {
        var copy = Object.assign({}, lastOvernightData);
        if (entry) copy[symbol] = entry;
        else delete copy[symbol];
        lastOvernightData = copy;
    }

    function setMarketSession(symbol, meta) {
        var periods = meta.currentTradingPeriod || ({});
        var previous = marketSessions[symbol] || ({});
        var copy = Object.assign({}, marketSessions);
        copy[symbol] = {
            "pre": periods.pre || null,
            "regular": periods.regular || null,
            "post": periods.post || null,
            "supportsOvernight": Sessions.supportsOvernight(meta),
            "hasPrePost": meta.hasPrePostMarketData !== 0 && meta.hasPrePostMarketData !== false,
            "crypto": meta.instrumentType === "CRYPTOCURRENCY",
            "priceHint": Number(meta.priceHint) || 0,
            "instrumentType": String(meta.instrumentType || ""),
            "currency": Symbols.quoteCurrency(meta, symbol),
            // The exchange's UTC offset, used to project the next open onto the
            // exchange's own weekday when the metadata still describes today's session.
            "offset": Number(meta.gmtoffset) || 0,
            // Time of the latest regular quote, used to tell a fresh open quote from
            // the previous close that Yahoo still returns during the first seconds.
            // Extended-hours responses can repeat an older time; never go backwards.
            "quoteTime": Math.max(meta.regularMarketTime || 0, previous.quoteTime || 0)
        };
        marketSessions = copy;
    }

    function hasSession(symbol) {
        return !!marketSessions[symbol];
    }

    // Drop every symbol's extended data, keeping the sessions so status still works.
    function clearExtended() {
        extendedData = ({});
        lastExtendedData = ({});
        overnightData = ({});
        lastOvernightData = ({});
    }

    function clearLastExtended() {
        lastExtendedData = ({});
        lastOvernightData = ({});
    }

    // "open", "pre", "post" or "closed" for the exchange the symbol trades on.
    function statusFor(symbol) {
        var session = marketSessions[symbol];
        if (!session) return "";
        // Read the clock so QML re-evaluates callers when a session boundary passes.
        if (marketClock < 0) return "";
        return Sessions.status(session, Math.floor(Date.now() / 1000));
    }

    // The next regular-session boundary for the market-data card: { kind: "open" or
    // "close", at: epoch seconds }, or null when there is nothing to announce.
    function boundaryFor(symbol) {
        var session = marketSessions[symbol];
        if (!session) return null;
        // Read the clock so the hint re-evaluates when a session boundary passes.
        if (marketClock < 0) return null;
        return Sessions.nextBoundary(session, statusFor(symbol), Math.floor(Date.now() / 1000));
    }

    // The extended-session boundary beside it: { kind: "afterHoursEnd" or "preOpen",
    // at: epoch seconds }, or null.
    function extendedBoundaryFor(symbol) {
        var session = marketSessions[symbol];
        if (!session) return null;
        if (marketClock < 0) return null;
        return Sessions.nextExtendedBoundary(session, statusFor(symbol),
                                             Math.floor(Date.now() / 1000));
    }

    function hasPrePostDataFor(symbol) {
        var session = marketSessions[symbol];
        return session ? session.hasPrePost : true;
    }

    // True when the instrument's market is closed: outside every session, or in a
    // pre/post window for an instrument without extended-hours trading (indices).
    function isMarketClosedFor(symbol) {
        var session = marketSessions[symbol];
        if (!session) return false;
        return Sessions.isClosed(session, statusFor(symbol));
    }

    // True while the regular session has started but its first quote has not arrived.
    function awaitingFirstRegularQuote(symbol) {
        var session = marketSessions[symbol];
        if (!session || !session.regular) return false;
        // Read the clock so the waiting state re-evaluates at the session boundary.
        if (marketClock < 0) return false;
        return Sessions.awaitingFirstRegularQuote(session, Math.floor(Date.now() / 1000));
    }

    // The extended quote to show for a symbol: the live one while its session runs, or —
    // when the option is enabled — the last one after the market closes. The session
    // checks keep a Friday after-hours quote from being shown during a later pre-market.
    function extendedQuoteFor(symbol) {
        if (!showExtendedHours) return undefined;
        var status = statusFor(symbol);
        var session = marketSessions[symbol];
        if (status === "open" && awaitingFirstRegularQuote(symbol)) {
            // The market is open, but Yahoo has not published the first regular trade
            // yet. Keep showing the last pre-market quote instead of the previous close.
            if (!session || !session.regular) return undefined;
            var last = lastExtendedData[symbol];
            var preStart = session.pre && session.pre.start < session.regular.start
                           ? session.pre.start : (session.regular.start - 12 * 3600);
            if (last && last.kind === "pre" && last.time >= preStart && last.time < session.regular.start)
                return last;
            return undefined;
        }
        if (status === "closed") {
            if (!keepExtendedAfterClose) return undefined;
            // The last extended quote of the most recent session, kept so it can still
            // be shown once the market closes. Overnight prints are newer than the
            // after-hours one, so pick the latest rather than a fixed priority.
            var chartLast = lastExtendedData[symbol];
            var overnightLast = lastOvernightData[symbol];
            if (chartLast && overnightLast)
                return Number(overnightLast.time || 0) > Number(chartLast.time || 0)
                       ? overnightLast : chartLast;
            return chartLast || overnightLast;
        }
        if (status === "overnight") {
            var overnight = overnightData[symbol] || lastOvernightData[symbol];
            var overnightWindow = Sessions.overnightFor(session, Math.floor(Date.now() / 1000));
            if (!overnight || !overnightWindow || !overnight.time) return undefined;
            if (!Chart.inExtendedSession(overnightWindow, overnight.time, "overnight"))
                return undefined;
            return overnight;
        }
        var entry = extendedData[symbol];
        if (!entry || !session || !entry.time) return undefined;
        var period = status === "pre" ? session.pre : (status === "post" ? session.post : null);
        if (!period) return undefined;
        if (!Chart.inExtendedSession(period, entry.time, status)) return undefined;
        if ((status === "pre" && entry.kind !== "pre")
            || (status === "post" && entry.kind !== "post")) return undefined;
        return entry;
    }

    // The chart API returns pre/post candles when asked for them. The current session
    // comes from the metadata, not from the last candle alone: Yahoo keeps serving the
    // last session's candles after it has ended.
    function processExtendedData(symbol, json) {
        try {
            var result = json.chart.result[0];
            var meta = result.meta;
            setMarketSession(symbol, meta);
            var status = statusFor(symbol);
            if (status === "open") { setExtendedData(symbol, null); return; }
            if (status === "overnight") {
                // The chart reply has no overnight window; the quote snapshot does.
                setExtendedData(symbol, null);
                fetchOvernight(symbol);
                return;
            }
            if (status === "closed" && !keepExtendedAfterClose) {
                setExtendedData(symbol, null);
                return;
            }
            if (!hasPrePostDataFor(symbol)) { setExtendedData(symbol, null); return; }

            var closes = result.indicators.quote[0].close;
            var stamps = result.timestamp;
            if (!stamps || !closes) { setExtendedData(symbol, null); return; }

            var last = -1;
            for (var i = closes.length - 1; i >= 0; i--) {
                if (closes[i] !== null) { last = i; break; }
            }
            if (last < 0) { setExtendedData(symbol, null); return; }

            var session = marketSessions[symbol];
            var period = null;
            // The session is kept as an untranslated kind as well, so the checks further
            // down never depend on the wording of the (translated) label.
            var kind = "";
            var label = "";
            if (status === "pre" || status === "post") {
                period = status === "pre" ? session.pre : session.post;
                kind = status;
                label = status === "pre" ? i18n("Pre-Market") : i18n("After-Hours");
            } else {
                // Closed: keep the last session's quote if the option asks for it. The
                // session comes from meta.tradingPeriods, not currentTradingPeriod: the
                // latter already describes the next trading day before its pre-market
                // starts, while the last candle still belongs to the previous day's
                // after-hours. Looking only at today's periods dropped that quote and
                // left "No after-hours" on screen after a restart.
                var days = Chart.tradingDays(meta);
                for (var d = days.length - 1; d >= 0 && !period; d--) {
                    if (Chart.inExtendedSession(days[d].post, stamps[last], "post")) {
                        period = days[d].post;
                        kind = "post";
                        label = i18n("After-Hours");
                    } else if (Chart.inExtendedSession(days[d].pre, stamps[last], "pre")) {
                        period = days[d].pre;
                        kind = "pre";
                        label = i18n("Pre-Market");
                    }
                }
            }
            if (!Chart.inExtendedSession(period, stamps[last], kind)) {
                setExtendedData(symbol, null);
                return;
            }

            var base = meta.regularMarketPrice;
            if (!base) { setExtendedData(symbol, null); return; }

            var price = closes[last];
            var change = price - base;
            var pct = base > 0 ? (change / base) * 100 : 0;
            // Extended quotes use the same precision as the regular quote.
            var decimals = Format.decimalsFor(meta, priceDecimals);
            var entry = {
                "kind": kind,
                "label": label,
                "time": stamps[last],
                "decimals": decimals,
                "price": Format.currencySymbol(Symbols.quoteCurrency(meta, symbol))
                         + Format.number(price, false, decimals, formatPrices),
                "change": Format.number(change, true, decimals, formatPrices),
                "pct": Format.percent(pct, formatPrices),
                "isPos": change >= 0,
                "isNeutral": Format.isUnchanged(change, pct, decimals)
            };
            setExtendedData(symbol, entry);
            setLastExtendedData(symbol, entry);
        } catch (e) { console.log("Error parsing extended hours: " + e); }
    }

    function fetchExtendedHours(symbol) {
        YahooChart.getExtended(symbol, function(response, error) {
            if (!error) processExtendedData(symbol, response);
        });
    }

    function rawNumber(value) {
        if (value === null || value === undefined) return NaN;
        if (typeof value === "object") return Number(value.raw);
        return Number(value);
    }

    function rawPercent(value) {
        if (value === null || value === undefined) return NaN;
        // quoteSummary's price module returns a ratio ({ raw: 0.0023, fmt: "0.23%" }),
        // while v7/finance/quote returns a plain percentage number (0.23).
        if (typeof value === "object") return Number(value.raw) * 100;
        return Number(value);
    }

    // The overnight quote comes from the quote endpoint (overnightMarket*), with the
    // pre-market fields as a fallback; the timestamp guards against stale prints.
    function processOvernightPrice(symbol, priceData) {
        var session = marketSessions[symbol];
        var overnightWindow = Sessions.overnightFor(session, Math.floor(Date.now() / 1000));
        if (!overnightWindow) return;
        var price = rawNumber(priceData &&
            (priceData.overnightMarketPrice !== undefined && priceData.overnightMarketPrice !== null
             ? priceData.overnightMarketPrice : priceData.preMarketPrice));
        var time = rawNumber(priceData &&
            (priceData.overnightMarketTime !== undefined && priceData.overnightMarketTime !== null
             ? priceData.overnightMarketTime : priceData.preMarketTime));
        if (!(price > 0) || !(time > 0)) {
            setOvernightData(symbol, null);
            return;
        }
        if (!Chart.inExtendedSession(overnightWindow, time, "overnight")) {
            setOvernightData(symbol, null);
            return;
        }
        var base = rawNumber(priceData && priceData.regularMarketPrice);
        var change = isFinite(base) && base > 0
            ? price - base
            : rawNumber(priceData &&
                (priceData.overnightMarketChange !== undefined && priceData.overnightMarketChange !== null
                 ? priceData.overnightMarketChange : priceData.preMarketChange));
        var pct = isFinite(base) && base > 0
            ? (change / base) * 100
            : rawPercent(priceData &&
                (priceData.overnightMarketChangePercent !== undefined && priceData.overnightMarketChangePercent !== null
                 ? priceData.overnightMarketChangePercent : priceData.preMarketChangePercent));
        if (!isFinite(change)) change = 0;
        if (!isFinite(pct)) pct = 0;
        var decimals = Format.decimalsFor({
            "priceHint": session.priceHint,
            "regularMarketPrice": base,
            "instrumentType": session.instrumentType
        }, priceDecimals);
        var entry = {
            "kind": "overnight",
            "label": i18n("Overnight"),
            "time": time,
            "decimals": decimals,
            "price": Format.currencySymbol(session.currency)
                     + Format.number(price, false, decimals, formatPrices),
            "change": Format.number(change, true, decimals, formatPrices),
            "pct": Format.percent(pct, formatPrices),
            "isPos": change >= 0,
            "isNeutral": Format.isUnchanged(change, pct, decimals)
        };
        setOvernightData(symbol, entry);
        setLastOvernightData(symbol, entry);
    }

    // Queue the symbol for a single batched v7/finance/quote call so a multi-stock
    // watchlist refreshes all overnight quotes in one request.
    function fetchOvernight(symbol) {
        if (!showExtendedHours) return;
        var session = marketSessions[symbol];
        if (!Sessions.overnightFor(session, Math.floor(Date.now() / 1000))) return;
        if (pendingOvernightSymbols.indexOf(symbol) < 0)
            pendingOvernightSymbols = pendingOvernightSymbols.concat([symbol]);
        overnightBatchTimer.restart();
    }

    function flushOvernightBatch() {
        var batch = pendingOvernightSymbols;
        pendingOvernightSymbols = [];
        if (!showExtendedHours || batch.length === 0) return;
        QuoteSummary.fetchOvernightBatch(batch, function(bySymbol, error) {
            if (!error) {
                for (var i = 0; i < batch.length; i++) {
                    var sym = batch[i];
                    var quote = bySymbol[String(sym).trim().toUpperCase()] || null;
                    if (quote) processOvernightPrice(sym, quote);
                }
                return;
            }
            // Fall back to the quoteSummary price module only if the quote endpoint
            // itself failed; missing overnightMarketPrice for an individual symbol simply
            // means it has no Blue Ocean ATS print.
            for (var j = 0; j < batch.length; j++) {
                (function(sym) {
                    QuoteSummary.fetchPrice(sym, function(priceData, priceError) {
                        if (!priceError && priceData) processOvernightPrice(sym, priceData);
                    });
                })(batch[j]);
            }
        });
    }

    Timer {
        id: overnightBatchTimer
        interval: 50
        repeat: false
        onTriggered: market.flushOvernightBatch()
    }

    Timer {
        interval: 60000
        repeat: true
        running: market.showExtendedHours
        onTriggered: market.marketClock++
    }
}
