import Foundation

extension HTMLExporter {
    /// Page template from resources split at the data and summary placeholders
    struct Template {
        /// Page start before the data with the language and title filled in
        let head: String

        /// Part between the data and the no-JavaScript summary
        let middle: String

        /// Page end after the summary
        let tail: String

        /// Reads the template from resources and fills in the language and title
        init(language: String, title: String) throws {
            guard
                let url = Bundle.module.url(
                    forResource: Constants.resourceName,
                    withExtension: Constants.resourceExtension
                )
            else {
                throw CocoaError(.fileNoSuchFile)
            }

            let text = try String(contentsOf: url, encoding: .utf8)
            let parts = text.components(separatedBy: Constants.dataMarker)

            guard parts.count == Constants.partCount else {
                throw CocoaError(.fileReadCorruptFile)
            }

            let rest = parts[1].components(separatedBy: Constants.summaryMarker)

            guard rest.count == Constants.partCount else {
                throw CocoaError(.fileReadCorruptFile)
            }

            let safeLanguage = HTMLExporter.escaped(language)
            let safeTitle = HTMLExporter.escaped(title)

            self.head = parts[0]
                .replacingOccurrences(of: Constants.languageMarker, with: safeLanguage)
                .replacingOccurrences(of: Constants.titleMarker, with: safeTitle)
            self.middle = rest[0]
            self.tail = rest[1]
        }
    }
}

// MARK: - Constants

private extension HTMLExporter.Template {
    enum Constants {
        /// Template file name in resources
        static let resourceName = "ExportTemplate"

        /// Template file extension
        static let resourceExtension = "html"

        /// Placeholder for the page data
        static let dataMarker = "<!--MOTH_DATA-->"

        /// Placeholder for the no-JavaScript summary
        static let summaryMarker = "<!--MOTH_NOSCRIPT-->"

        /// Placeholder for the page language
        static let languageMarker = "{{lang}}"

        /// Placeholder for the page title
        static let titleMarker = "{{title}}"

        /// Number of parts the template splits into around one placeholder
        static let partCount = 2
    }
}
