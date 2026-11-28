import Foundation

// MARK: - Строки

extension HTMLExporter {
    /// Локализованные тексты сводки без JavaScript, английский базовый
    enum Text {
        /// Язык строк ресурсов, на нём страница открывается без JavaScript
        static var language: String {
            return Bundle.module.preferredLocalizations.first ?? Constants.defaultLanguage
        }

        /// Заголовок страницы
        static var title: String {
            return String(localized: "html.title", bundle: .module)
        }

        /// Формат числа записей и запусков
        static var counts: String {
            return String(localized: "html.counts", bundle: .module)
        }

        /// Подпись версии приложения
        static var app: String {
            return String(localized: "html.app", bundle: .module)
        }

        /// Подпись числа ошибок
        static var errors: String {
            return String(localized: "html.errors", bundle: .module)
        }

        /// Подпись числа предупреждений
        static var warnings: String {
            return String(localized: "html.warnings", bundle: .module)
        }

        /// Подпись числа информационных записей
        static var info: String {
            return String(localized: "html.info", bundle: .module)
        }

        /// Подпись числа отладочных записей
        static var debug: String {
            return String(localized: "html.debug", bundle: .module)
        }

        /// Просьба включить JavaScript
        static var enableJavaScript: String {
            return String(localized: "html.enableJavaScript", bundle: .module)
        }
    }
}

// MARK: - Константы

private extension HTMLExporter.Text {
    enum Constants {
        /// Язык, если у ресурсов не нашлось подходящего
        static let defaultLanguage = "en"
    }
}
