#if os(iOS)
import Foundation
import MothCore

/// Тексты ленты с числами
enum FeedText {
    /// Ссылка-кнопка в тексте баннера
    enum Link: String {
        /// Ошибки текущего запуска
        case errors = "moth-banner:errors"

        /// Медленные запросы текущего запуска
        case slow = "moth-banner:slow"

        /// Ссылка по адресу из текста, nil – адрес не из баннера
        init?(url: URL) {
            self.init(rawValue: url.absoluteString)
        }
    }

    /// Текст баннера с числами-ссылками, часть с нулевым счётчиком опущена, nil-локаль – системная
    nonisolated static func banner(
        errors: Int,
        slow: Int,
        locale: Locale? = nil
    ) -> AttributedString {
        var parts: [AttributedString] = []

        if errors > .zero {
            parts.append(
                FeedText.link(
                    FeedText.format(Constants.errorsKey, errors, locale: locale),
                    to: Link.errors
                )
            )
        }

        if slow > .zero {
            parts.append(
                FeedText.link(
                    FeedText.format(Constants.slowKey, slow, locale: locale),
                    to: Link.slow
                )
            )
        }

        let conjunction = AttributedString(
            Constants.space + FeedText.text(Constants.andKey, locale: locale) + Constants.space
        )
        var text = AttributedString(FeedText.text(Constants.prefixKey, locale: locale))

        for (index, part) in parts.enumerated() {
            text += index == .zero ? AttributedString(Constants.space) : conjunction
            text += part
        }

        return text
    }

    /// Текст плашки новых записей со стрелкой и склонённым числом
    nonisolated static func pending(_ count: Int, locale: Locale? = nil) -> String {
        return FeedText.format(Constants.pendingKey, count, locale: locale)
    }

    /// Подпись над списком шторки фильтра: склонённое число записей в выборке
    nonisolated static func filterTotal(_ count: Int, locale: Locale? = nil) -> String {
        return FeedText.format(Constants.filterTotalKey, count, locale: locale)
    }
}

// MARK: - Капсулы фильтров

extension FeedText {
    /// Капсула уровня: «Уровень: все» или выбранные уровни от серьёзных к простым
    nonisolated static func levelChip(_ levels: Set<LogLevel>, locale: Locale? = nil) -> String {
        let selected = LogLevel.allCases.reversed().filter { level in
            return levels.contains(level)
        }
        let value = selected.isEmpty
            ? FeedText.text(Constants.anyLevelKey, locale: locale)
            : selected.map { level in return LevelFormatter(level: level, locale: locale).title }
                .joined(separator: Constants.listSeparator)

        return String(format: FeedText.text(Constants.levelKey, locale: locale), value)
    }

    /// Капсула категории: «Категория» или «Категория: выбранные» в порядке списка шторки
    nonisolated static func categoryChip(
        _ categories: Set<LogCategory>,
        choices: [LogCategory],
        locale: Locale? = nil
    ) -> String {
        let selected = choices.filter { category in return categories.contains(category) }

        guard selected.isEmpty == false else {
            return FeedText.text(Constants.categoryKey, locale: locale)
        }

        let value = selected.map { category in return category.rawValue }
            .joined(separator: Constants.listSeparator)

        return String(format: FeedText.text(Constants.categoryValueKey, locale: locale), value)
    }
}

// MARK: - Помощники

private extension FeedText {
    /// Часть текста со ссылкой-кнопкой
    nonisolated static func link(_ text: String, to link: Link) -> AttributedString {
        var part = AttributedString(text)
        part.link = URL(string: link.rawValue)

        return part
    }

    /// Строка с числом по правилам множественного числа языка локали
    nonisolated static func format(_ key: String, _ count: Int, locale: Locale?) -> String {
        return String(
            format: FeedText.text(key, locale: locale),
            locale: locale ?? Locale.current,
            count
        )
    }

    /// Строка на языке локали, nil – язык системы
    nonisolated static func text(_ key: String, locale: Locale?) -> String {
        return locale.map { locale in
            return Strings.text(key, locale: locale)
        } ?? Strings.text(key)
    }
}

// MARK: - Константы

private extension FeedText {
    enum Constants {
        /// Ключ начала баннера
        static let prefixKey = "feed.banner.prefix"

        /// Ключ союза между частями баннера
        static let andKey = "feed.banner.and"

        /// Ключ числа ошибок, склоняется
        static let errorsKey = "feed.banner.errors"

        /// Ключ числа медленных запросов, склоняется
        static let slowKey = "feed.banner.slow"

        /// Ключ плашки новых записей, склоняется
        static let pendingKey = "feed.pending"

        /// Ключ подписи шторки фильтра, склоняется
        static let filterTotalKey = "feed.filter.total"

        /// Ключ капсулы уровня с выбранным значением
        static let levelKey = "feed.level"

        /// Ключ значения «все» в капсуле уровня
        static let anyLevelKey = "feed.level.any"

        /// Ключ капсулы категории без выбора
        static let categoryKey = "feed.category"

        /// Ключ капсулы категории с выбранными
        static let categoryValueKey = "feed.category.value"

        /// Разделитель выбранных значений в капсуле
        static let listSeparator = ", "

        /// Пробел между словами
        static let space = " "
    }
}
#endif
