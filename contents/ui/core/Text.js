.pragma library
// Text helpers shared by the views. The tooltip and the watchlist build rich-text
// labels, so values coming from a feed (and translated captions) are escaped before
// they are embedded in HTML.

function escapeHtml(value) {
    return String(value === undefined || value === null ? "" : value)
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;");
}

// A plain-text copy for controls that always parse rich text and expose no
// textFormat (Qt Quick Controls' ToolTip.text). Removing the angle brackets keeps a
// feed value from opening a tag; entities such as "&lt;" stay inert text.
function plainText(value) {
    return String(value === undefined || value === null ? "" : value)
        .replace(/[<>]/g, "");
}

// One-pass HTML entity decode so "&amp;lt;" becomes "&lt;" and is never decoded twice.
// Callers still render headlines as plain text, so decoded tags remain literal text.
function decodeEntities(value) {
    var named = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'" };
    return String(value === undefined || value === null ? "" : value).replace(
        /&(#[xX][0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);/g,
        function (match, entity) {
            if (entity.charAt(0) !== "#") return named[entity];
            var hex = entity.charAt(1) === "x" || entity.charAt(1) === "X";
            var code = parseInt(entity.substring(hex ? 2 : 1), hex ? 16 : 10);
            if (!isFinite(code) || code <= 0 || code > 0x10FFFF) return match;
            return String.fromCodePoint(code);
        });
}
