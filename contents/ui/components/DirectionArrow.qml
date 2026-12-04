import QtQuick

// A direction triangle drawn with the panel indicator's proportions: eight pixels wide
// for every nine high, filling its own box. Views size it from the cap height of the
// text beside it (`capHeight`) and centre it on those capitals, so every arrow in the
// app looks the same whatever the font is. A day with no change draws a short bar.
Canvas {
    id: arrow

    property bool up: true
    // No change: a short horizontal bar instead of a triangle.
    property bool neutral: false
    property color color: "white"
    // Height of the capitals of the text the arrow belongs to.
    property real capHeight: 9

    implicitWidth: Math.round(capHeight * 8 / 9)
    implicitHeight: Math.round(capHeight)
    width: implicitWidth
    height: implicitHeight

    onColorChanged: requestPaint()
    onUpChanged: requestPaint()
    onNeutralChanged: requestPaint()
    onCapHeightChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        ctx.fillStyle = arrow.color;
        if (arrow.neutral) {
            var bar = Math.max(1, Math.round(arrow.capHeight / 9));
            ctx.fillRect(0, Math.round((arrow.height - bar) / 2), arrow.width, bar);
            return;
        }
        var w = arrow.width;
        var h = arrow.height;
        ctx.beginPath();
        if (arrow.up) {
            ctx.moveTo(w / 2, 0);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
        } else {
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(w / 2, h);
        }
        ctx.closePath();
        ctx.fill();
    }
}
