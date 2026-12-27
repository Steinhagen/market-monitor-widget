.pragma library
// Yahoo's analyst price-target history. quoteSummary is crumb-protected: a successful
// call needs the cookie set by fc.yahoo.com and the crumb token from
// /v1/test/getcrumb. Both are kept for the session, and an expired crumb (HTTP 401) is
// refreshed once before the call is retried.
//
// done(items, summary, error) — items and summary are null on failure.

.import "../../core/Http.js" as Http
.import "../../domain/analysts.js" as Analyst

var crumb = "";
var loading = false;
var queue = [];

function fetch(symbol, done) {
    ensureCrumb(function(token) {
        fetchSummary(symbol, token, false, done);
    }, function(error) {
        done(null, null, error);
    });
}

// One crumb request at a time; callers wait until it succeeds or fails.
function ensureCrumb(onSuccess, onFailure) {
    if (crumb !== "") {
        onSuccess(crumb);
        return;
    }
    queue.push({ success: onSuccess, failure: onFailure });
    if (loading) return;
    loading = true;
    // Warm the cookie; the reply itself is not used.
    Http.getText("https://fc.yahoo.com", { timeout: 15000 }, function() {
        requestCrumb();
    });
}

function requestCrumb() {
    Http.getText("https://query1.finance.yahoo.com/v1/test/getcrumb", { timeout: 15000 },
        function(text, error) {
            var token = String(text === undefined || text === null ? "" : text).trim();
            if (!error && token !== "") {
                crumb = token;
                finishCrumb("");
                return;
            }
            finishCrumb(error ? "crumb request failed: " + error.message : "crumb request failed");
        });
}

function finishCrumb(error) {
    var pending = queue;
    queue = [];
    loading = false;
    for (var i = 0; i < pending.length; i++) {
        if (error === "") pending[i].success(crumb);
        else pending[i].failure(error);
    }
    if (error !== "") console.log("Analyst price targets: " + error);
}

// A quote snapshot is crumb-protected too. Unlike the analyst module, this call only
// needs the price module: it carries pre/post/overnightMarket* fields.
function fetchPrice(symbol, done) {
    ensureCrumb(function(token) {
        fetchPriceSummary(symbol, token, false, done);
    }, function(error) {
        done(null, error);
    });
}

function priceSummaryUrl(symbol, token) {
    return "https://query1.finance.yahoo.com/v10/finance/quoteSummary/"
         + encodeURIComponent(symbol)
         + "?modules=price&crumb=" + encodeURIComponent(token);
}

function fetchPriceSummary(symbol, token, retried, done) {
    Http.getJson(priceSummaryUrl(symbol, token), { timeout: 20000 }, function(reply, error) {
        if (error && error.status === 401 && !retried) {
            crumb = "";
            ensureCrumb(function(nextToken) {
                fetchPriceSummary(symbol, nextToken, true, done);
            }, function(crumbError) {
                done(null, crumbError);
            });
            return;
        }
        if (error) {
            done(null, error.message);
            return;
        }
        var result = reply && reply.quoteSummary && reply.quoteSummary.result;
        var price = result && result[0] && result[0].price;
        done(price || null, price ? "" : "no price module in the reply");
    });
}

// The quote endpoint carries the current overnight print when asked with overnightPrice=true
// and the overnightMarket* fields. quoteSummary no longer returns those fields.
function fetchOvernight(symbol, done) {
    fetchOvernightBatch([symbol], function(bySymbol, error) {
        if (error) {
            done(null, error);
            return;
        }
        var key = String(symbol || "").trim().toUpperCase();
        var quote = bySymbol[key] || null;
        done(quote, quote ? "" : "no quote in the reply");
    });
}

// Batches multiple symbols into one v7/finance/quote request so multi-stock watchlists
// do not issue one crumb-protected HTTP call per ticker during overnight hours.
function fetchOvernightBatch(symbols, done) {
    var list = normalizeSymbols(symbols);
    if (list.length === 0) {
        done({}, "");
        return;
    }
    ensureCrumb(function(token) {
        fetchOvernightQuoteBatch(list, token, false, done);
    }, function(error) {
        done({}, error);
    });
}

function normalizeSymbols(symbols) {
    var raw = Array.isArray(symbols) ? symbols : [symbols];
    var out = [];
    var seen = {};
    for (var i = 0; i < raw.length; i++) {
        var clean = String(raw[i] === undefined || raw[i] === null ? "" : raw[i]).trim();
        if (clean === "") continue;
        var key = clean.toUpperCase();
        if (seen[key]) continue;
        seen[key] = true;
        out.push(clean);
    }
    return out;
}

function overnightQuoteUrl(symbols, token) {
    var list = normalizeSymbols(symbols);
    var encoded = list.map(function(s) { return encodeURIComponent(s); }).join(",");
    return "https://query1.finance.yahoo.com/v7/finance/quote?symbols="
         + encoded
         + "&fields=overnightMarketPrice,overnightMarketTime,overnightMarketChange,overnightMarketChangePercent"
         + ",preMarketPrice,preMarketTime,preMarketChange,preMarketChangePercent"
         + ",postMarketPrice,postMarketTime,regularMarketPrice,regularMarketTime,marketState"
         + "&overnightPrice=true&crumb=" + encodeURIComponent(token);
}

function fetchOvernightQuoteBatch(symbols, token, retried, done) {
    Http.getJson(overnightQuoteUrl(symbols, token), { timeout: 20000 }, function(reply, error) {
        if (error && error.status === 401 && !retried) {
            crumb = "";
            ensureCrumb(function(nextToken) {
                fetchOvernightQuoteBatch(symbols, nextToken, true, done);
            }, function(crumbError) {
                done({}, crumbError);
            });
            return;
        }
        if (error) {
            done({}, error.message);
            return;
        }
        var result = reply && reply.quoteResponse && reply.quoteResponse.result;
        var bySymbol = {};
        if (Array.isArray(result)) {
            for (var i = 0; i < result.length; i++) {
                var item = result[i];
                if (item && item.symbol)
                    bySymbol[String(item.symbol).trim().toUpperCase()] = item;
            }
        }
        done(bySymbol, "");
    });
}

function summaryUrl(symbol, token) {
    return "https://query1.finance.yahoo.com/v10/finance/quoteSummary/"
         + encodeURIComponent(symbol)
         + "?modules=upgradeDowngradeHistory,financialData&crumb="
         + encodeURIComponent(token);
}

function fetchSummary(symbol, token, retried, done) {
    Http.getJson(summaryUrl(symbol, token), { timeout: 20000 }, function(reply, error) {
        if (error && error.status === 401 && !retried) {
            // The crumb has expired (or was issued for another cookie). Get a new one
            // once and retry the same symbol.
            crumb = "";
            ensureCrumb(function(nextToken) {
                fetchSummary(symbol, nextToken, true, done);
            }, function(crumbError) {
                done(null, null, crumbError);
            });
            return;
        }
        if (error) {
            done(null, null, error.message);
            return;
        }
        var parsed;
        try {
            parsed = Analyst.parse(reply);
        } catch (e) {
            done(null, null, "could not parse the reply: " + e);
            return;
        }
        done(parsed.items, parsed.summary, "");
    });
}
