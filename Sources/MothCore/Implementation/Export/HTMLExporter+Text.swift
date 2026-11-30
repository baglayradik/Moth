import Foundation

// MARK: - Strings

extension HTMLExporter {
    /// Localized texts of the no-JavaScript summary with English as the base
    enum Text {
        /// App language among the export translations, the page opens in it without JavaScript
        static let language = HTMLExporter.Text.language(for: Bundle.main.preferredLocalizations)

        /// Export translation closest to the given languages, English when nothing matches
        static func language(for preferences: [String]) -> String {
            let languages = Bundle.preferredLocalizations(
                from: Bundle.module.localizations,
                forPreferences: preferences
            )

            return languages.first ?? Constants.defaultLanguage
        }

        /// Page title
        static var title: String {
            return HTMLExporter.Text.string(Constants.titleKey)
        }

        /// Format of the entry and launch counts
        static var counts: String {
            return HTMLExporter.Text.string(Constants.countsKey)
        }

        /// App version label
        static var app: String {
            return HTMLExporter.Text.string(Constants.appKey)
        }

        /// Error count label
        static var errors: String {
            return HTMLExporter.Text.string(Constants.errorsKey)
        }

        /// Warning count label
        static var warnings: String {
            return HTMLExporter.Text.string(Constants.warningsKey)
        }

        /// Info entry count label
        static var info: String {
            return HTMLExporter.Text.string(Constants.infoKey)
        }

        /// Debug entry count label
        static var debug: String {
            return HTMLExporter.Text.string(Constants.debugKey)
        }

        /// Prompt to open the file in a browser that runs JavaScript
        static var openInBrowser: String {
            return HTMLExporter.Text.string(Constants.openInBrowserKey)
        }
    }
}

// MARK: - Helpers

private extension HTMLExporter.Text {
    /// Translation in the page language, the module bundle when there is no translation folder
    static let bundle: Bundle = Bundle.module
        .path(forResource: HTMLExporter.Text.language, ofType: Constants.lprojExtension)
        .flatMap { path in return Bundle(path: path) } ?? Bundle.module

    /// String in the page language
    static func string(_ key: String) -> String {
        return HTMLExporter.Text.bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}

// MARK: - Constants

private extension HTMLExporter.Text {
    enum Constants {
        /// Language used when the resources have no matching one
        static let defaultLanguage = "en"

        /// Translation folder extension
        static let lprojExtension = "lproj"

        /// Localization key of the page title
        static let titleKey = "html.title"

        /// Localization key of the entry and launch counts format
        static let countsKey = "html.counts"

        /// Localization key of the app version label
        static let appKey = "html.app"

        /// Localization key of the error count label
        static let errorsKey = "html.errors"

        /// Localization key of the warning count label
        static let warningsKey = "html.warnings"

        /// Localization key of the info entry count label
        static let infoKey = "html.info"

        /// Localization key of the debug entry count label
        static let debugKey = "html.debug"

        /// Localization key of the prompt to open the file in a browser
        static let openInBrowserKey = "html.openInBrowser"
    }
}
