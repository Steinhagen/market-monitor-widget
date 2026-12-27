import QtQuick

// Shared helpers for the custom tooltip card and the rich-text fallback.
QtObject {
    function statusText(applet, ticker) {
        if (applet.isMarketClosedFor(ticker))
            return i18nc("@item:market status", "Closed");
        var status = applet.marketStatusFor(ticker);
        if (status === "open") return i18nc("@item:market status", "Open");
        if (status === "pre") return i18nc("@item:market status", "Pre");
        if (status === "post") return i18nc("@item:market status", "After");
        if (status === "overnight") return i18nc("@item:market status", "Overnight");
        return "";
    }

    // Half-open [start, end) slice of at most `maxRows` rows centred on `active`.
    function tooltipWindow(count, active, maxRows) {
        var start = 0;
        if (count > maxRows) {
            var focus = active >= 0 ? active : 0;
            start = Math.max(0, Math.min(focus - Math.floor(maxRows / 2), count - maxRows));
        }
        return { start: start, end: Math.min(count, start + maxRows) };
    }
}
