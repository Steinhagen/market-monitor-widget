import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A miniature of what the widget shows in each display mode: the price header and
// the chart, the list rows with name and price, or both side by side. It mirrors
// the rows of the real widget at a size that still fits a settings card.
Item {
    id: root

    // 0: chart only, 1: list only, 2: chart and list side by side.
    property int mode: 0

    implicitHeight: Kirigami.Units.gridUnit * 4.8
    clip: true

    readonly property color mutedColor: Qt.rgba(Kirigami.Theme.textColor.r,
                                                Kirigami.Theme.textColor.g,
                                                Kirigami.Theme.textColor.b, 0.55)
    readonly property color faintColor: Qt.rgba(Kirigami.Theme.textColor.r,
                                                Kirigami.Theme.textColor.g,
                                                Kirigami.Theme.textColor.b, 0.18)
    readonly property int tinyFont: Math.max(5, Math.round(Kirigami.Units.gridUnit * 0.36))
    readonly property int smallFont: Math.max(6, Math.round(Kirigami.Units.gridUnit * 0.40))

    // Ticker symbols are identifiers, not translated text.
    readonly property var rows: [
        { symbol: "TLV.RO", name: "Electrica", price: "RON 30.15", change: "+0.42%", color: Kirigami.Theme.positiveTextColor },
        { symbol: "WINE.RO", name: "Purcari", price: "RON 20.90", change: "0.00%", color: root.mutedColor },
        { symbol: "AAPL", name: "Apple", price: "$278.12", change: "+1.20%", color: Kirigami.Theme.positiveTextColor },
        { symbol: "NVDA", name: "NVIDIA", price: "$139.08", change: "-7.63%", color: Kirigami.Theme.negativeTextColor }
    ]

    function drawChart(ctx, w, h) {
        if (w < 4 || h < 4)
            return;
        var fg = Kirigami.Theme.textColor;
        var muted = Qt.rgba(fg.r, fg.g, fg.b, 0.35);
        ctx.strokeStyle = muted;
        ctx.lineWidth = 1;
        ctx.setLineDash([2, 2]);
        ctx.beginPath();
        ctx.moveTo(0, h * 0.60);
        ctx.lineTo(w, h * 0.60);
        ctx.stroke();
        ctx.setLineDash([]);

        var points = [0.86, 0.72, 0.88, 0.55, 0.62, 0.40, 0.48, 0.25, 0.32, 0.16, 0.08];
        ctx.strokeStyle = Kirigami.Theme.positiveTextColor;
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        for (var i = 0; i < points.length; i++) {
            var x = w * i / (points.length - 1);
            var y = h * points[i];
            if (i === 0)
                ctx.moveTo(x, y);
            else
                ctx.lineTo(x, y);
        }
        ctx.stroke();
    }

    component ChangeChip: Rectangle {
        id: chip
        property string label
        property color fg: Kirigami.Theme.textColor

        implicitWidth: chipLabel.implicitWidth + 6
        implicitHeight: chipLabel.implicitHeight + 1
        radius: 2
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(chip.fg.r, chip.fg.g, chip.fg.b, 0.45)

        Label {
            id: chipLabel
            anchors.centerIn: parent
            text: chip.label
            color: chip.fg
            font.pixelSize: root.tinyFont
        }
    }

    component ChartArea: Canvas {
        Layout.fillWidth: true
        Layout.fillHeight: true
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            root.drawChart(ctx, width, height);
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
    }

    component PreviewRow: RowLayout {
        id: previewRow
        property var rowData

        Layout.fillWidth: true
        spacing: 2

        Label {
            text: previewRow.rowData ? previewRow.rowData.symbol : ""
            font.bold: true
            font.pixelSize: root.smallFont
        }

        Label {
            text: previewRow.rowData ? previewRow.rowData.name : ""
            color: root.mutedColor
            font.pixelSize: root.tinyFont
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        ChangeChip {
            label: previewRow.rowData ? previewRow.rowData.change : ""
            fg: previewRow.rowData ? previewRow.rowData.color : root.mutedColor
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.gridUnit / 4
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r,
                              Kirigami.Theme.textColor.g,
                              Kirigami.Theme.textColor.b, 0.10)
    }

    // Chart only.
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: 1
        visible: root.mode === 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 3

            Label {
                text: "▲ TLV.RO"
                font.bold: true
                font.pixelSize: root.smallFont
            }

            Label {
                text: "RON 30.15"
                color: root.mutedColor
                font.pixelSize: root.tinyFont
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            ChangeChip {
                label: "+0.42%"
                fg: Kirigami.Theme.positiveTextColor
            }
        }

        ChartArea {
            Layout.topMargin: 1
            Layout.bottomMargin: 1
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 2

            Label {
                text: "10:00"
                color: root.mutedColor
                font.pixelSize: root.tinyFont
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "12:46"
                color: root.mutedColor
                font.pixelSize: root.tinyFont
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "15:52"
                color: root.mutedColor
                font.pixelSize: root.tinyFont
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "18:28"
                color: root.mutedColor
                font.pixelSize: root.tinyFont
            }
        }
    }

    // List only.
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: 1
        visible: root.mode === 1

        Repeater {
            model: root.rows
            delegate: RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 3

                Label {
                    text: modelData.symbol
                    font.bold: true
                    font.pixelSize: root.smallFont
                }

                Label {
                    text: modelData.name
                    color: root.mutedColor
                    font.pixelSize: root.tinyFont
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Label {
                    text: modelData.price
                    font.pixelSize: root.tinyFont
                }

                ChangeChip {
                    label: modelData.change
                    fg: modelData.color
                }
            }
        }
    }

    // Chart and list side by side.
    Item {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        visible: root.mode === 2

        ColumnLayout {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * 0.46
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    text: "▲ TLV.RO"
                    font.bold: true
                    font.pixelSize: root.tinyFont
                }

                Item { Layout.fillWidth: true }

                ChangeChip {
                    label: "+0.42%"
                    fg: Kirigami.Theme.positiveTextColor
                }
            }

            ChartArea { }
        }

        Rectangle {
            id: dividerLine
            anchors.left: parent.left
            anchors.leftMargin: parent.width * 0.46 + 2
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: root.faintColor
        }

        ColumnLayout {
            anchors.left: dividerLine.right
            anchors.leftMargin: 4
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            spacing: 1

            Repeater {
                model: root.rows
                delegate: PreviewRow {
                    rowData: modelData
                    Layout.fillHeight: true
                }
            }
        }
    }
}
