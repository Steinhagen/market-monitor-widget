import QtQuick

// Human-readable exchange names for the badge tooltip. Yahoo often reports only the
// short code (BVB for the Bucharest Stock Exchange), so these names fill the gap when
// the feed has nothing longer to show. They are read by the user, so they are
// translated; the short codes themselves stay as they are.
QtObject {
    function fullName(code) {
        switch (String(code === undefined || code === null ? "" : code).toUpperCase()) {
        case "BVB": return i18nc("@info:exchange", "Bucharest Stock Exchange");
        case "NASDAQ": return i18nc("@info:exchange", "Nasdaq Stock Market");
        case "NYSE": return i18nc("@info:exchange", "New York Stock Exchange");
        case "AMEX": return i18nc("@info:exchange", "NYSE American");
        case "ARCA": return i18nc("@info:exchange", "NYSE Arca");
        case "BATS": return i18nc("@info:exchange", "Cboe BZX");
        case "OTC": return i18nc("@info:exchange", "OTC Markets");
        case "FRA": return i18nc("@info:exchange", "Frankfurt Stock Exchange");
        case "LSE": return i18nc("@info:exchange", "London Stock Exchange");
        case "EPA": return i18nc("@info:exchange", "Euronext Paris");
        case "AMS": return i18nc("@info:exchange", "Euronext Amsterdam");
        case "EBR": return i18nc("@info:exchange", "Euronext Brussels");
        case "ELI": return i18nc("@info:exchange", "Euronext Lisbon");
        case "BIT": return i18nc("@info:exchange", "Borsa Italiana");
        case "BME": return i18nc("@info:exchange", "BME Spanish Exchanges");
        case "SIX": return i18nc("@info:exchange", "SIX Swiss Exchange");
        case "VIE": return i18nc("@info:exchange", "Wiener Börse");
        case "PRG": return i18nc("@info:exchange", "Prague Stock Exchange");
        case "WSE": return i18nc("@info:exchange", "Warsaw Stock Exchange");
        case "BUD": return i18nc("@info:exchange", "Budapest Stock Exchange");
        case "ATH": return i18nc("@info:exchange", "Athens Exchange");
        case "IST": return i18nc("@info:exchange", "Borsa Istanbul");
        case "TLV": return i18nc("@info:exchange", "Tel Aviv Stock Exchange");
        }
        return "";
    }
}
