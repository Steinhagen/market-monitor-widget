.pragma library

.import "../../domain/symbols.js" as Symbols

// Reading, validating and writing the JSON backup files used by the Import / Export
// configuration page. Keeping this in a small library (instead of in the page) makes
// the format easy to test and keeps the QML side focused on the UI.

// Backups written before the Market Monitor rename carry the old Plasma Stock
// Monitor id. They use the same format 1 schema (plus the legacy theme keys), so
// accepting the old id is enough to import them alongside current backups; new
// exports use the current id.
var APPLICATION_ID = "io.github.steinhagen.marketmonitor";
var LEGACY_APPLICATION_ID = "io.github.steinhagen.plasmastockmonitor";
var FORMAT_VERSION = 1;

// "Portfolio and watchlist" data. These settings are exported together with the lots
// because a portfolio total is meaningless without its currency and display mode.
var DATA_KEYS = [
    "ticker",
    "isMultiMode",
    "showTwoList",
    "multiTickers",
    "portfolioData",
    "showPortfolioMode",
    "portfolioCurrency"
];

// Everything else the user can configure. The exchange-rate cache is deliberately not
// part of a backup: it is downloaded again and is not a user preference.
var SETTINGS_KEYS = [
    "themePreset",
    "themeColors",
    "twoColumnLeftWidth",
    "selectedTicker",
    "mouseRowLeftAction",
    "mouseMiddleAction",
    "mouseDoubleClickAction",
    "sortAlphabetically",
    "swapNameAndTicker",
    "showNameAndTicker",
    "symbolDisplayMode",
    "refreshInterval",
    "chartRange",
    "chartViewRange",
    "showChartRangeButtons",
    "chartStyle",
    "chartLineStyle",
    "showChartStyleButtons",
    "showChartVolume",
    "showAnalystTargets",
    "showChartHover",
    "showNews",
    "newsSourceYahoo",
    "newsSourceBvb",
    "newsSourceGoogle",
    "newsLanguage",
    "newsLanguages",
    "newsCount",
    "newsRefreshMinutes",
    "limitHours",
    "skipWeekendRefresh",
    "startHour",
    "startMinute",
    "endHour",
    "endMinute",
    "tickerColor",
    "tickerOpacity",
    "priceColor",
    "priceOpacity",
    "positiveColor",
    "negativeColor",
    "bgOpacity",
    "hideChangePercentage",
    "showListScrollBar",
    "autoCycle",
    "autoCycleInterval",
    "hideTimestamps",
    "alternatePricePercent",
    "alternateInterval",
    "fixedPanelWidth",
    "panelWidth",
    "panelBoldSymbol",
    "panelShowMarketStatus",
    "formatPrices",
    "priceDecimals",
    "showExtendedHours",
    "keepExtendedAfterClose",
    "showChartAxis",
    "showTimeAxis"
];

var BOOL_KEYS = {
    isMultiMode: true,
    showTwoList: true,
    showPortfolioMode: true,
    sortAlphabetically: true,
    swapNameAndTicker: true,
    showNameAndTicker: true,
    limitHours: true,
    skipWeekendRefresh: true,
    hideTimestamps: true,
    hideChangePercentage: true,
    showListScrollBar: true,
    autoCycle: true,
    alternatePricePercent: true,
    fixedPanelWidth: true,
    panelBoldSymbol: true,
    panelShowMarketStatus: true,
    formatPrices: true,
    showExtendedHours: true,
    keepExtendedAfterClose: true,
    showChartAxis: true,
    showTimeAxis: true,
    showChartRangeButtons: true,
    showChartStyleButtons: true,
    showChartVolume: true,
    showAnalystTargets: true,
    showChartHover: true,
    showNews: true,
    newsSourceYahoo: true,
    newsSourceBvb: true,
    newsSourceGoogle: true
};

// [minimum, maximum] for every integer setting. The ranges mirror the SpinBoxes and
// Sliders in the configuration pages, so an imported value cannot put the UI in a state
// it would not let the user create.
var INT_RANGES = {
    themePreset: [0, 1],
    themeColors: [0, 2],
    twoColumnLeftWidth: [0, 20000],
    chartStyle: [0, 1],
    chartLineStyle: [0, 1],
    refreshInterval: [1, 360],
    priceDecimals: [-1, 6],
    startHour: [0, 23],
    startMinute: [0, 59],
    endHour: [0, 23],
    endMinute: [0, 59],
    tickerOpacity: [0, 100],
    priceOpacity: [0, 100],
    bgOpacity: [0, 100],
    autoCycleInterval: [3, 3600],
    alternateInterval: [3, 3600],
    panelWidth: [0, 1000],
    newsCount: [5, 50],
    newsRefreshMinutes: [10, 240],
    symbolDisplayMode: [0, 3]
};

var COLOR_KEYS = {
    tickerColor: true,
    priceColor: true,
    positiveColor: true,
    negativeColor: true
};

// Hex colours (#RGB, #RGBA, #RRGGBB, #AARRGGBB) or Qt/SVG named colours ("red").
var COLOR_PATTERN = /^(?:#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})|[a-zA-Z]{3,32})$/;

// Keys that must never be copied from untrusted JSON onto a plain object.
var FORBIDDEN_KEYS = { "__proto__": true, "constructor": true, "prototype": true };

var CHART_RANGES = ["1D", "5D", "1M", "6M", "YTD", "1Y", "5Y", "Max"];

// Keys from older backups. They are never exported, only read while importing so
// migrateLegacyTheme() can turn them into the current theme keys.
var LEGACY_THEME_KEYS = ["selectedTheme", "desktopThemeSource"];

// Settings from older backups. Read and migrated on import, never exported.
var LEGACY_SETTINGS_KEYS = ["hideDecimals"];

var MOUSE_ACTIONS = {
    mouseRowLeftAction: ["select", "open"],
    mouseMiddleAction: ["refresh", "open", "none"],
    mouseDoubleClickAction: ["open", "none"]
};

function has(object, key) {
    return Object.prototype.hasOwnProperty.call(object, key);
}

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value);
}

function isNumber(value) {
    return typeof value === "number" && isFinite(value);
}

function failure(code, key, detail) {
    return { ok: false, code: code, key: key || "", detail: detail || "" };
}

function copyObject(object) {
    var copy = {};
    for (var key in object) {
        if (has(object, key) && !has(FORBIDDEN_KEYS, key)) copy[key] = object[key];
    }
    return copy;
}

// The widget stores the lots as a JSON string in one config entry. Backups use a real
// array so they stay readable and editable; the string is rebuilt when importing.
function parsePortfolio(raw) {
    if (raw === undefined || raw === null || raw === "") {
        return { ok: true, lots: [] };
    }

    var value = raw;
    if (typeof raw === "string") {
        try {
            value = JSON.parse(raw);
        } catch (e) {
            return failure("invalidPortfolio");
        }
    }
    if (!Array.isArray(value)) {
        return failure("invalidPortfolio");
    }

    var lots = [];
    for (var i = 0; i < value.length; i++) {
        var lot = value[i];
        if (!isObject(lot)) {
            return failure("invalidLot", "", String(i + 1));
        }
        if (typeof lot.ticker !== "string" || !Symbols.isValidSymbol(lot.ticker)) {
            return failure("invalidLot", "", String(i + 1));
        }
        var shares = Number(lot.shares);
        if (!isFinite(shares) || shares <= 0) {
            return failure("invalidLot", "", String(i + 1));
        }
        var averageCost = Number(lot.averageCost);
        if (!isFinite(averageCost) || averageCost < 0) {
            return failure("invalidLot", "", String(i + 1));
        }

        var currency = lot.currency === undefined || lot.currency === null || String(lot.currency).trim() === ""
                       ? "USD"
                       : String(lot.currency).trim().toUpperCase();
        if (!/^[A-Z]{3}$/.test(currency)) {
            return failure("invalidLot", "", String(i + 1));
        }

        // Keep unknown fields (so a backup from a newer version does not silently lose
        // data) and normalise the fields the widget knows about.
        var clean = copyObject(lot);
        clean.ticker = lot.ticker.trim().toUpperCase();
        clean.shares = shares;
        clean.averageCost = averageCost;
        clean.currency = currency;
        if (lot.addedDate && !isNaN(Date.parse(String(lot.addedDate)))) {
            clean.addedDate = String(lot.addedDate);
        } else {
            delete clean.addedDate;
        }
        if (lot.details !== undefined && lot.details !== null && String(lot.details).trim() !== "") {
            clean.details = String(lot.details);
        } else {
            delete clean.details;
        }
        lots.push(clean);
    }
    return { ok: true, lots: lots };
}

function validateValue(key, value) {
    if (has(BOOL_KEYS, key)) {
        if (typeof value !== "boolean") return failure("invalidValue", key);
        return { ok: true, value: value };
    }

    if (has(INT_RANGES, key)) {
        if (!isNumber(value)) return failure("invalidValue", key);
        var rounded = Math.round(value);
        var range = INT_RANGES[key];
        if (rounded < range[0] || rounded > range[1]) return failure("outOfRange", key);
        return { ok: true, value: rounded };
    }

    if (has(COLOR_KEYS, key)) {
        if (typeof value !== "string") return failure("invalidValue", key);
        var color = value.trim();
        if (!COLOR_PATTERN.test(color)) return failure("invalidValue", key);
        return { ok: true, value: color };
    }

    if (has(MOUSE_ACTIONS, key)) {
        if (typeof value !== "string" || MOUSE_ACTIONS[key].indexOf(value) < 0)
            return failure("invalidValue", key);
        return { ok: true, value: value };
    }

    if (key === "chartRange" || key === "chartViewRange") {
        if (typeof value !== "string") return failure("invalidValue", key);
        // An empty chartViewRange means "use the list's configured range".
        if (key === "chartViewRange" && value === "") return { ok: true, value: "" };
        if (CHART_RANGES.indexOf(value) < 0) return failure("invalidValue", key);
        return { ok: true, value: value };
    }

    if (key === "ticker" || key === "selectedTicker") {
        if (typeof value !== "string") return failure("invalidValue", key);
        var symbol = value.trim().toUpperCase();
        // Empty means "not set" (the applet shows its placeholder); anything else
        // has to be a symbol the quote request can use.
        if (symbol !== "" && !Symbols.isValidSymbol(symbol)) return failure("invalidValue", key);
        return { ok: true, value: symbol };
    }

    if (key === "newsLanguages") {
        if (typeof value !== "string") return failure("invalidValue", key);
        var parts = value.split(",");
        var clean = [];
        for (var i = 0; i < parts.length; i++) {
            var part = parts[i].trim().toLowerCase();
            if (part === "") continue;
            if (!/^[a-z]{2}$/.test(part)) return failure("invalidValue", key);
            if (clean.indexOf(part) < 0) clean.push(part);
        }
        return { ok: true, value: clean.join(",") };
    }

    if (key === "newsLanguage") {
        if (value !== "system" && value !== "systemFallback" && value !== "english" && value !== "multi")
            return failure("invalidValue", key);
        return { ok: true, value: value };
    }

    if (key === "multiTickers") {
        if (typeof value !== "string") return failure("invalidValue", key);
        var parts = value.split(",");
        var tickers = [];
        for (var i = 0; i < parts.length; i++) {
            var part = parts[i].trim().toUpperCase();
            if (part === "") continue;
            if (!Symbols.isValidSymbol(part)) return failure("invalidValue", key);
            if (tickers.indexOf(part) < 0) tickers.push(part);
        }
        return { ok: true, value: tickers.join(", ") };
    }

    if (key === "portfolioCurrency") {
        if (typeof value !== "string") return failure("invalidValue", key);
        var currency = value.trim().toUpperCase();
        if (!/^[A-Z]{3}$/.test(currency)) return failure("invalidValue", key);
        return { ok: true, value: currency };
    }

    return failure("invalidValue", key);
}

// Builds the object that is written to disk. `config` is a plain object with the values
// of the cfg_ properties of the configuration page.
function buildBackup(config, scope, exportedAt) {
    var backup = {
        application: APPLICATION_ID,
        format: FORMAT_VERSION,
        exportedAt: exportedAt,
        scope: scope
    };

    if (scope === "data" || scope === "all") {
        var data = {};
        for (var i = 0; i < DATA_KEYS.length; i++) {
            var key = DATA_KEYS[i];
            if (key === "portfolioData") continue;
            if (has(config, key) && config[key] !== undefined) data[key] = config[key];
        }

        var portfolio = parsePortfolio(config.portfolioData);
        if (portfolio.ok) {
            data.portfolio = portfolio.lots;
        } else if (config.portfolioData) {
            // Preserve an unparseable value rather than exporting an empty portfolio.
            data.portfolioData = String(config.portfolioData);
        }
        backup.data = data;
    }

    if (scope === "settings" || scope === "all") {
        var settings = {};
        for (var j = 0; j < SETTINGS_KEYS.length; j++) {
            var setting = SETTINGS_KEYS[j];
            if (has(config, setting) && config[setting] !== undefined) {
                settings[setting] = config[setting];
            }
        }
        // A configuration saved before the theme migration still has the -1 sentinels.
        // Export the values the applet would resolve, so the backup stays importable.
        // A stored Custom preset is mapped to the desktop source it used.
        var theme = legacyThemeValues(config.selectedTheme);
        if (!(settings.themePreset >= 0)) {
            settings.themePreset = theme.preset;
        } else if (Number(settings.themePreset) === 2) {
            settings.themePreset = Number(config.desktopThemeSource) === 1 ? 1 : 0;
        }
        if (!(settings.themeColors >= 0)) settings.themeColors = theme.colors;
        backup.settings = settings;
    }

    return backup;
}

function toJson(backup) {
    return JSON.stringify(backup, null, 2) + "\n";
}

function collectData(rawData) {
    var data = null;
    var portfolioRaw;
    if (has(rawData, "portfolio")) portfolioRaw = rawData.portfolio;
    else if (has(rawData, "portfolioData")) portfolioRaw = rawData.portfolioData;

    if (portfolioRaw !== undefined) {
        var portfolio = parsePortfolio(portfolioRaw);
        if (!portfolio.ok) return portfolio;
        data = { portfolioData: JSON.stringify(portfolio.lots) };
    }

    for (var i = 0; i < DATA_KEYS.length; i++) {
        var key = DATA_KEYS[i];
        if (key === "portfolioData" || !has(rawData, key)) continue;
        var validated = validateValue(key, rawData[key]);
        if (!validated.ok) return validated;
        if (!data) data = {};
        data[key] = validated.value;
    }
    return data ? { ok: true, data: data } : { ok: true, data: null };
}

// Values for the new theme keys derived from the old single theme choice. Used both
// while importing an old backup and while exporting a configuration the applet has not
// migrated yet.
function legacyThemeValues(selectedTheme) {
    var legacy = Number(selectedTheme);
    if (!isFinite(legacy)) legacy = -1;
    // The new default for a fresh placement is Plasma + System.
    var values = { preset: 1, colors: 2 };
    if (legacy === 0) {
        values.preset = 0;
        values.colors = 0;
    } else if (legacy === 1) {
        values.preset = 0;
        values.colors = 1;
    }
    return values;
}

// Old backups stored a single selectedTheme (0 = Light, 1 = Dark, 2 = Plasma). Adapt
// them to the preset/colors keys. New keys that are already present always win, so
// importing a new backup is unchanged.
function migrateLegacyTheme(settings) {
    if (!isObject(settings)) return settings;
    var hasNew = has(settings, "themePreset") || has(settings, "themeColors");
    if (hasNew || !has(settings, "selectedTheme")) return settings;

    var values = legacyThemeValues(settings.selectedTheme);
    settings.themePreset = values.preset;
    settings.themeColors = values.colors;
    return settings;
}

// The old "Remove decimals" boolean became the priceDecimals choice: true maps to a
// fixed 0, false to the new automatic default. Backups written by 1.2 and older only
// carry hideDecimals, so they keep working after the rename.
function migrateLegacyPriceDecimals(settings) {
    if (!isObject(settings)) return settings;
    if (!has(settings, "hideDecimals")) return settings;
    if (!has(settings, "priceDecimals")) {
        settings.priceDecimals = settings.hideDecimals === true ? 0 : -1;
    }
    delete settings.hideDecimals;
    return settings;
}

// The Custom preset was removed. An old backup that used it keeps the background its
// desktop used: Plasma when desktopThemeSource is 1, otherwise Application.
function migrateCustomPreset(settings) {
    if (!isObject(settings)) return settings;
    if (Number(settings.themePreset) === 2) {
        settings.themePreset = Number(settings.desktopThemeSource) === 1 ? 1 : 0;
    }
    return settings;
}

// Parses and validates a backup file. Returns either
//   { ok: true, data: {...}|null, settings: {...}|null }
// or
//   { ok: false, code: "...", key: "...", detail: "..." }.
function parseBackup(text) {
    if (typeof text !== "string") return failure("invalidJson");
    if (text.charCodeAt(0) === 0xFEFF) text = text.substring(1);
    text = text.trim();
    if (text === "") return failure("emptyFile");

    var root;
    try {
        root = JSON.parse(text);
    } catch (e) {
        return failure("invalidJson");
    }

    // A bare array is accepted as a portfolio-only file (handy for hand-made backups).
    if (Array.isArray(root)) {
        var legacy = parsePortfolio(root);
        if (!legacy.ok) return legacy;
        return { ok: true, data: { portfolioData: JSON.stringify(legacy.lots) }, settings: null };
    }

    if (!isObject(root)) return failure("notBackup");

    if (root.application !== undefined
            && root.application !== APPLICATION_ID
            && root.application !== LEGACY_APPLICATION_ID) {
        return failure("notBackup");
    }
    if (root.format !== undefined) {
        var format = Number(root.format);
        if (!isFinite(format) || format < 1) return failure("notBackup");
        if (format > FORMAT_VERSION) return failure("newerFormat");
    }

    var rawData = isObject(root.data) ? root.data : (Array.isArray(root.data) ? { portfolio: root.data } : null);
    var rawSettings = isObject(root.settings) ? root.settings : null;

    // Also accept a flat file that contains the keys directly. This makes the exported
    // JSON easy to edit by hand and keeps backups from older/manual tools working.
    if (!rawData) {
        var flatData = {};
        for (var i = 0; i < DATA_KEYS.length; i++) {
            if (has(root, DATA_KEYS[i])) flatData[DATA_KEYS[i]] = root[DATA_KEYS[i]];
        }
        if (Object.keys(flatData).length > 0) {
            rawData = flatData;
        } else if (has(root, "portfolio") && Array.isArray(root.portfolio)) {
            rawData = { portfolio: root.portfolio };
        }
    }
    if (!rawSettings) {
        var flatSettings = {};
        for (var j = 0; j < SETTINGS_KEYS.length; j++) {
            if (has(root, SETTINGS_KEYS[j])) flatSettings[SETTINGS_KEYS[j]] = root[SETTINGS_KEYS[j]];
        }
        for (var l = 0; l < LEGACY_THEME_KEYS.length; l++) {
            if (has(root, LEGACY_THEME_KEYS[l])) flatSettings[LEGACY_THEME_KEYS[l]] = root[LEGACY_THEME_KEYS[l]];
        }
        for (var m = 0; m < LEGACY_SETTINGS_KEYS.length; m++) {
            if (has(root, LEGACY_SETTINGS_KEYS[m])) flatSettings[LEGACY_SETTINGS_KEYS[m]] = root[LEGACY_SETTINGS_KEYS[m]];
        }
        if (Object.keys(flatSettings).length > 0) rawSettings = flatSettings;
    }

    if (!rawData && !rawSettings) return failure("notBackup");

    var data = null;
    if (rawData) {
        var collected = collectData(rawData);
        if (!collected.ok) return collected;
        data = collected.data;
    }

    var settings = null;
    if (rawSettings) {
        rawSettings = migrateLegacyTheme(rawSettings);
        rawSettings = migrateCustomPreset(rawSettings);
        rawSettings = migrateLegacyPriceDecimals(rawSettings);
        for (var k = 0; k < SETTINGS_KEYS.length; k++) {
            var settingKey = SETTINGS_KEYS[k];
            if (!has(rawSettings, settingKey)) continue;
            var value = validateValue(settingKey, rawSettings[settingKey]);
            if (!value.ok) return value;
            if (!settings) settings = {};
            settings[settingKey] = value.value;
        }
    }

    if (!data && !settings) return failure("notBackup");
    return { ok: true, data: data, settings: settings };
}
