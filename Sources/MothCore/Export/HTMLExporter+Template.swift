import Foundation

extension HTMLExporter {
    /// Шаблон страницы из ресурсов, разрезанный по местам подстановки данных и сводки
    struct Template {
        /// Начало страницы до данных, язык и заголовок уже подставлены
        let head: String

        /// Часть между данными и сводкой без JavaScript
        let middle: String

        /// Конец страницы после сводки
        let tail: String

        /// Читает шаблон из ресурсов и подставляет язык и заголовок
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

            guard parts.count == 2 else {
                throw CocoaError(.fileReadCorruptFile)
            }

            let rest = parts[1].components(separatedBy: Constants.summaryMarker)

            guard rest.count == 2 else {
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

// MARK: - Константы

private extension HTMLExporter.Template {
    enum Constants {
        /// Имя файла шаблона в ресурсах
        static let resourceName = "ExportTemplate"

        /// Расширение файла шаблона
        static let resourceExtension = "html"

        /// Место данных страницы
        static let dataMarker = "<!--MOTH_DATA-->"

        /// Место сводки без JavaScript
        static let summaryMarker = "<!--MOTH_NOSCRIPT-->"

        /// Место языка страницы
        static let languageMarker = "{{lang}}"

        /// Место заголовка страницы
        static let titleMarker = "{{title}}"
    }
}
