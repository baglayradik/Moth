import Foundation

// MARK: - Строки

extension HTMLExporter {
    /// Локализованные тексты сводки без JavaScript, английский базовый
    enum Text {
        /// Язык приложения среди переводов выгрузки, на нём страница открывается без JavaScript
        static var language: String {
            return HTMLExporter.Text.language(for: Bundle.main.preferredLocalizations)
        }

        /// Перевод выгрузки, ближайший к заданным языкам, без совпадения – английский
        static func language(for preferences: [String]) -> String {
            let languages = Bundle.preferredLocalizations(
                from: Bundle.module.localizations,
                forPreferences: preferences
            )

            return languages.first ?? Constants.defaultLanguage
        }

        /// Заголовок страницы
        static var title: String {
            return HTMLExporter.Text.string("html.title")
        }

        /// Формат числа записей и запусков
        static var counts: String {
            return HTMLExporter.Text.string("html.counts")
        }

        /// Подпись версии приложения
        static var app: String {
            return HTMLExporter.Text.string("html.app")
        }

        /// Подпись числа ошибок
        static var errors: String {
            return HTMLExporter.Text.string("html.errors")
        }

        /// Подпись числа предупреждений
        static var warnings: String {
            return HTMLExporter.Text.string("html.warnings")
        }

        /// Подпись числа информационных записей
        static var info: String {
            return HTMLExporter.Text.string("html.info")
        }

        /// Подпись числа отладочных записей
        static var debug: String {
            return HTMLExporter.Text.string("html.debug")
        }

        /// Просьба открыть файл в браузере, где работает JavaScript
        static var openInBrowser: String {
            return HTMLExporter.Text.string("html.openInBrowser")
        }
    }
}

// MARK: - Помощники

private extension HTMLExporter.Text {
    /// Строка на языке страницы, без папки перевода – из бандла модуля
    static func string(_ key: String) -> String {
        let bundle = Bundle.module
            .path(forResource: HTMLExporter.Text.language, ofType: Constants.lprojExtension)
            .flatMap { path in return Bundle(path: path) } ?? Bundle.module

        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}

// MARK: - Константы

private extension HTMLExporter.Text {
    enum Constants {
        /// Язык, если у ресурсов не нашлось подходящего
        static let defaultLanguage = "en"

        /// Расширение папки перевода
        static let lprojExtension = "lproj"
    }
}
