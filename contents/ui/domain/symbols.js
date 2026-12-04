.pragma library
// Display helpers for a symbol: the company name, the ticker as shown in the widget,
// the exchange badge and the combined "Name (TICK)" label. Pure string work; the font
// metrics that shorten a label live in the QML view.

.import "exchanges.js" as Exchanges

// Yahoo returns some non-US short names from a fixed-width vendor field: the company
// name is padded with spaces and followed by a share-class letter, e.g.
// "DEUTSCHE LUFTHANSA AG         V". That padding is not part of the name, so use the
// long name for those quotes and collapse any whitespace that is left over.
function companyName(meta, fallback) {
    var m = meta || {};
    var shortName = m.shortName ? String(m.shortName).trim() : "";
    var longName = m.longName ? String(m.longName).trim() : "";
    var name = /\s{2,}/.test(shortName) && longName !== "" ? longName : (shortName || longName);
    return name.replace(/\s+/g, " ").trim() || fallback;
}

// What the widget shows for a ticker. The stored symbol always stays the full Yahoo
// one: it is the key for quote requests, portfolio lots and the selected row.
// mode: 0 = full symbol, 1 = base symbol, 2 = base symbol with an exchange badge,
// 3 = base symbol with an exchange badge for all markets including US tickers.
function displayTicker(ticker, mode) {
    var clean = Exchanges.upper(ticker);
    return Number(mode) === 0 ? clean : Exchanges.baseSymbol(clean);
}

// The symbols the widget accepts from a backup, a search result or a typed field.
// Yahoo uses letters, digits and these separators (^GSPC, EURUSD=X, BRK-B, BRD.RO,
// M&M.NS); anything else could break a request URL or is not a symbol at all.
var SYMBOL_PATTERN = /^[A-Z0-9.^=_&+-]{1,32}$/;

function isValidSymbol(ticker) {
    var clean = String(ticker === undefined || ticker === null ? "" : ticker).trim().toUpperCase();
    return SYMBOL_PATTERN.test(clean);
}

// The currency a quote's price is expressed in. Yahoo fills meta.currency for most
// instruments, but some FX pairs come back with it empty (EURRON=X and GBPRON=X report
// "", while the other direction of the same pair, USDRON=X, reports "RON"). The pair's
// own ticker names both legs, and the second one is the currency the price is in:
// EURRON=X -> RON, and a short pair is the USD one, so JPY=X -> JPY. Only "…=X" currency
// instruments are guessed at; for shares, funds and crypto the field is passed through
// as-is, so nothing is invented when the feed leaves it out.
function quoteCurrency(meta, ticker) {
    var m = meta || {};
    var code = m.currency === undefined || m.currency === null ? "" : String(m.currency).trim();
    if (code !== "" && code !== "null") return code;

    var symbol = Exchanges.upper(m.symbol || ticker);
    if (Exchanges.upper(m.instrumentType) !== "CURRENCY" && !/=X$/.test(symbol)) return "";
    var pair = symbol.replace(/=X$/, "");
    if (!/^[A-Z]{3,6}$/.test(pair)) return "";
    return pair.length === 6 ? pair.substring(3) : pair;
}

// Short exchange label for the badge, or "" when badges are off, the symbol has no
// exchange suffix, or no exchange is known. The all-markets mode (3) also labels
// plain US tickers with the exchange name from the quote (NASDAQ, NYSE, ...).
function exchangeBadge(ticker, exchange, mode) {
    var m = Number(mode);
    if (m !== 2 && m !== 3) return "";
    if (m !== 3 && !Exchanges.hasSuffix(ticker)) return "";
    var label = String(exchange === undefined || exchange === null ? "" : exchange).trim();
    return label !== "" ? label : Exchanges.shortLabel(ticker, "", "");
}

// Name and ticker together: "Company Name (TICK)", or "TICK (Company Name)" when the
// "swap names" preference is on. Falls back to just the ticker while the name is not
// known yet or when Yahoo only returned the ticker as the name.
function nameAndTicker(name, ticker, swap, loadingText) {
    var t = (ticker || "").trim().toUpperCase();
    if (!name || name === loadingText || name.trim().toUpperCase() === t) return t;
    return swap ? t + " (" + name + ")" : name + " (" + t + ")";
}
