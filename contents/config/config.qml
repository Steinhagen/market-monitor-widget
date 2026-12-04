import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("General")
        icon: "configure"
        source: "settings/pages/general.qml"
    }
    ConfigCategory {
        name: i18n("Symbols & Lists")
        icon: "view-list-text"
        source: "settings/pages/symbolsLists.qml"
    }
    ConfigCategory {
        name: i18n("Chart & News")
        icon: "office-chart-line"
        source: "settings/pages/chartNews.qml"
    }
    ConfigCategory {
        name: i18n("Appearance & panel")
        icon: "preferences-desktop-color"
        source: "settings/pages/appearance.qml"
    }
    ConfigCategory {
        name: i18n("Portfolio Tracking")
        icon: "view-financial-account-investment"
        source: "settings/pages/portfolio.qml"
    }
    ConfigCategory {
        name: i18n("Backup")
        icon: "document-swap"
        source: "settings/pages/importExport.qml"
    }
}
