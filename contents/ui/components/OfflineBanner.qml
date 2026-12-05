import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One warning surface for cached values, shared by the list, the chart and Both mode.
// Keeping it in one place makes the wording, the amber tint and the retry action match
// wherever the user sees stale data.
Rectangle {
    id: banner

    property var applet
    property string detail: ""

    readonly property color warningColor: applet ? applet.warningTextColor : "#e0b25a"

    implicitHeight: bannerContent.implicitHeight + 20
    radius: 10
    color: Qt.rgba(warningColor.r, warningColor.g, warningColor.b, 0.10)
    border.width: 1
    border.color: Qt.rgba(warningColor.r, warningColor.g, warningColor.b, 0.38)

    RowLayout {
        id: bannerContent

        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        Kirigami.Icon {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            source: "network-disconnect"
            color: banner.warningColor
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: i18n("Offline")
                color: banner.warningColor
                font.pixelSize: 12
                font.bold: true
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                text: banner.detail !== ""
                      ? banner.detail
                      : i18n("Cached data from %1", applet ? applet.cachedQuotesLabel : "")
                color: banner.warningColor
                opacity: 0.78
                font.pixelSize: 10
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
        }

        Button {
            objectName: "offlineRetryButton"
            Layout.alignment: Qt.AlignVCenter
            text: i18n("Retry")
            icon.name: "view-refresh"
            flat: true
            onClicked: if (applet) applet.refreshData()
        }
    }
}
