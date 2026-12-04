import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "../components/SettingsWindow.js" as ConfigWindow

Item {
    id: page

    Component.onCompleted: {
        ConfigWindow.apply(page, Window.window);
        Qt.callLater(function() { ConfigWindow.apply(page, Window.window); });
        priceDecimalsCombo.currentIndex =
            Math.max(0, priceDecimalsCombo.decimalValues.indexOf(page.cfg_priceDecimals));
        page.syncRowLeftCombo();
        page.syncMiddleCombo();
        page.syncDoubleCombo();
        page.syncPreset();
    }
    Window.onWindowChanged: ConfigWindow.apply(page, Window.window)

    property alias cfg_refreshInterval: intervalSpin.value

    property alias cfg_limitHours: limitHoursSwitch.checked
    property alias cfg_skipWeekendRefresh: skipWeekendRefreshSwitch.checked
    property alias cfg_hideTimestamps: hideTimestampsSwitch.checked
    property alias cfg_formatPrices: formatPricesSwitch.checked
    // -1 = automatic (Yahoo Finance), 0-6 = fixed number of decimals.
    property int cfg_priceDecimals: -1

    // The configuration dialog listens for this signal to enable Apply when a control
    // changes more than one alias at once (the precision combo writes one value).
    signal configurationChanged()

    property alias cfg_showExtendedHours: extendedHoursSwitch.checked
    property alias cfg_keepExtendedAfterClose: keepExtendedAfterCloseSwitch.checked
    property alias cfg_startHour: startHourSpin.value
    property alias cfg_startMinute: startMinuteSpin.value
    property alias cfg_endHour: endHourSpin.value
    property alias cfg_endMinute: endMinuteSpin.value

    // Mouse actions live on this page too: they are general interaction behaviour and
    // do not need a settings page of their own.
    property string cfg_mouseRowLeftAction: "select"
    property string cfg_mouseMiddleAction: "refresh"
    property string cfg_mouseDoubleClickAction: "open"

    // Selecting "Custom" is sticky until a preset is chosen again; otherwise the page
    // would immediately move the selector back to the preset matching the values.
    property bool customPreset: false

    function syncRowLeftCombo() {
        if (!rowLeftCombo) return;
        var index = rowLeftCombo.indexOfValue(page.cfg_mouseRowLeftAction);
        if (index >= 0) rowLeftCombo.currentIndex = index;
    }

    function syncMiddleCombo() {
        if (!middleCombo) return;
        var index = middleCombo.indexOfValue(page.cfg_mouseMiddleAction);
        if (index >= 0) middleCombo.currentIndex = index;
    }

    function syncDoubleCombo() {
        if (!doubleCombo) return;
        var index = doubleCombo.indexOfValue(page.cfg_mouseDoubleClickAction);
        if (index >= 0) doubleCombo.currentIndex = index;
    }

    function syncPreset() {
        if (!presetCombo) return;
        if (page.customPreset) {
            presetCombo.currentIndex = 2;
            return;
        }
        var index = 2;
        if (page.cfg_mouseRowLeftAction === "select"
            && page.cfg_mouseMiddleAction === "refresh"
            && page.cfg_mouseDoubleClickAction === "open") {
            index = 0;
        } else if (page.cfg_mouseRowLeftAction === "select"
                   && page.cfg_mouseMiddleAction === "refresh"
                   && page.cfg_mouseDoubleClickAction === "none") {
            index = 1;
        }
        presetCombo.currentIndex = index;
    }

    function applyPreset(index) {
        if (index === 2) {
            page.customPreset = true;
            page.syncPreset();
            return;
        }
        page.customPreset = false;
        if (index === 0) {
            page.cfg_mouseRowLeftAction = "select";
            page.cfg_mouseMiddleAction = "refresh";
            page.cfg_mouseDoubleClickAction = "open";
        } else if (index === 1) {
            page.cfg_mouseRowLeftAction = "select";
            page.cfg_mouseMiddleAction = "refresh";
            page.cfg_mouseDoubleClickAction = "none";
        }
        page.syncPreset();
        page.configurationChanged();
    }

    onCfg_mouseRowLeftActionChanged: {
        page.syncRowLeftCombo();
        page.syncPreset();
    }
    onCfg_mouseMiddleActionChanged: {
        page.syncMiddleCombo();
        page.syncPreset();
    }
    onCfg_mouseDoubleClickActionChanged: {
        page.syncDoubleCombo();
        page.syncPreset();
    }

    ScrollView {
        anchors.fill: parent
        anchors.margins: 20
        contentWidth: availableWidth
        clip: true

        Kirigami.FormLayout {
            width: parent.availableWidth

            SpinBox {
                id: intervalSpin
                Kirigami.FormData.label: i18n("Refresh Interval (minutes):")
                from: 1
                to: 360
            }

            CheckBox {
                id: limitHoursSwitch
                Kirigami.FormData.label: i18n("Active Hours:")
                text: i18n("Only refresh data during market hours")
            }

            CheckBox {
                id: skipWeekendRefreshSwitch
                Kirigami.FormData.label: i18n("Weekend Refresh:")
                text: i18n("Do not refresh data on weekends (Sat,Sun)")
            }

            RowLayout {
                visible: limitHoursSwitch.checked
                Kirigami.FormData.label: i18n("Market Open:")
                SpinBox { id: startHourSpin; from: 0; to: 23; }
                Label { text: ":" }
                SpinBox { id: startMinuteSpin; from: 0; to: 59; }
            }

            RowLayout {
                visible: limitHoursSwitch.checked
                Kirigami.FormData.label: i18n("Market Close:")
                SpinBox { id: endHourSpin; from: 0; to: 23; }
                Label { text: ":" }
                SpinBox { id: endMinuteSpin; from: 0; to: 59; }
            }

            CheckBox {
                id: hideTimestampsSwitch
                Kirigami.FormData.label: i18n("Update Timestamps:")
                text: i18n("Hide update timestamps")
            }

            CheckBox {
                id: formatPricesSwitch
                Kirigami.FormData.label: i18n("Value Formatting:")
                text: i18n("Format prices with commas (e.g. 1,000.00)")
            }

            ComboBox {
                id: priceDecimalsCombo
                Kirigami.FormData.label: i18n("Price Decimals:")
                // The first entry is automatic; the rest map to a fixed 0-6.
                readonly property var decimalValues: [-1, 0, 1, 2, 3, 4, 5, 6]
                model: [
                    i18n("Automatic (Yahoo Finance)"),
                    i18n("0 (whole numbers)"),
                    "1", "2", "3", "4", "5", "6"
                ]
                onActivated: {
                    page.cfg_priceDecimals = decimalValues[currentIndex];
                    page.configurationChanged();
                }
            }

            Label {
                Layout.fillWidth: true
                text: i18n("Automatic follows Yahoo Finance: usually 2 decimals for shares and 4 for exchange rates.")
                font.pixelSize: 10
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            CheckBox {
                id: extendedHoursSwitch
                Kirigami.FormData.label: i18n("Extended Hours:")
                text: i18n("Show pre-market and after-hours values and market-closed status")
            }

            CheckBox {
                id: keepExtendedAfterCloseSwitch
                Kirigami.FormData.label: i18n("When Closed:")
                text: i18n("Keep showing the last pre-market/after-hours quote")
                enabled: extendedHoursSwitch.checked
            }

            Item {
                Kirigami.FormData.isSection: true
                Kirigami.FormData.label: i18n("Mouse")
            }

            ComboBox {
                id: presetCombo
                Kirigami.FormData.label: i18n("Preset:")
                model: [
                    i18n("Standard"),
                    i18n("Minimal"),
                    i18n("Custom")
                ]
                onActivated: page.applyPreset(currentIndex)
            }

            ComboBox {
                id: rowLeftCombo
                Kirigami.FormData.label: i18n("List row, left click:")
                textRole: "text"
                valueRole: "value"
                model: [
                    { value: "select", text: i18n("Select for panel and chart") },
                    { value: "open", text: i18n("Open on Yahoo Finance") }
                ]
                onActivated: {
                    page.cfg_mouseRowLeftAction = currentValue;
                    page.customPreset = true;
                    page.syncPreset();
                    page.configurationChanged();
                }
            }

            ComboBox {
                id: middleCombo
                Kirigami.FormData.label: i18n("Middle click:")
                textRole: "text"
                valueRole: "value"
                model: [
                    { value: "refresh", text: i18n("Refresh") },
                    { value: "open", text: i18n("Open on Yahoo Finance") },
                    { value: "none", text: i18n("Do nothing") }
                ]
                onActivated: {
                    page.cfg_mouseMiddleAction = currentValue;
                    page.customPreset = true;
                    page.syncPreset();
                    page.configurationChanged();
                }
            }

            ComboBox {
                id: doubleCombo
                Kirigami.FormData.label: i18n("Double click:")
                textRole: "text"
                valueRole: "value"
                model: [
                    { value: "open", text: i18n("Open on Yahoo Finance") },
                    { value: "none", text: i18n("Do nothing") }
                ]
                onActivated: {
                    page.cfg_mouseDoubleClickAction = currentValue;
                    page.customPreset = true;
                    page.syncPreset();
                    page.configurationChanged();
                }
            }

            Label {
                Layout.fillWidth: true
                text: i18n("Middle click applies to the panel indicator, watchlist rows and the chart.")
                wrapMode: Text.WordWrap
                font.pixelSize: 10
                color: Kirigami.Theme.disabledTextColor
            }

            Label {
                Layout.fillWidth: true
                text: i18n("Right click always opens the context menu. Wheel behaviour is unchanged.")
                wrapMode: Text.WordWrap
                font.pixelSize: 10
                color: Kirigami.Theme.disabledTextColor
            }
        }
    }
}
