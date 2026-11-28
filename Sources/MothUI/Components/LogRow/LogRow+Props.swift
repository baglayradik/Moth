#if os(iOS)
import Foundation
import MothCore

extension LogRow {
    /// Содержимое карточки ленты
    struct Props: Equatable {
        /// Путь запроса или сообщение записи
        let title: String

        /// Категория записи, начало подзаголовка
        let category: LogCategory

        /// Хост запроса после категории, nil у обычной записи
        let subtitle: String?

        /// Бейдж уровня под временем, только у предупреждений и ошибок
        let level: LogRow.Badges.Item?

        /// Бейджи запроса: итог, метод и длительность, у обычной записи пусто
        let badges: [LogRow.Badges.Item]

        /// Собирает карточку по записи, порогу медленного запроса и языку, nil – системный
        nonisolated static func make(
            entry: LogEntry,
            slowThreshold: TimeInterval,
            locale: Locale? = nil
        ) -> LogRow.Props {
            guard let record = entry.network else {
                return LogRow.Props(
                    title: entry.message,
                    category: entry.category,
                    subtitle: nil,
                    level: LogRow.Props.levelBadge(of: entry.level),
                    badges: []
                )
            }

            return LogRow.Props(
                title: LogRow.Props.title(of: record),
                category: entry.category,
                subtitle: LogRow.Props.subtitle(of: record),
                level: LogRow.Props.levelBadge(of: entry.level),
                badges: LogRow.Props.badges(
                    of: record,
                    slowThreshold: slowThreshold,
                    locale: locale
                )
            )
        }
    }
}

// MARK: - Помощники

extension LogRow.Props {
    /// Путь запроса с query, «/» если пути нет, при невалидном адресе – сам адрес
    nonisolated static func title(of record: NetworkRecord) -> String {
        guard let url = URL(string: record.request.url) else {
            return record.request.url
        }

        let path = url.path.isEmpty ? Constants.root : url.path

        guard let query = url.query, query.isEmpty == false else {
            return path
        }

        return path + Constants.querySeparator + query
    }
}

private extension LogRow.Props {
    /// Бейдж предупреждения или ошибки, у отладки и инфо бейджа нет: таких записей большинство
    nonisolated static func levelBadge(of level: LogLevel) -> LogRow.Badges.Item? {
        switch level {
        case .debug, .info:
            return nil

        case .warning, .error:
            return LogRow.Badges.Item(
                text: LevelFormatter(level: level).title,
                tone: LogRow.Badges.Tone.level(level),
                monospaced: false
            )
        }
    }

    /// Хост запроса, при пустом хосте – весь адрес
    nonisolated static func subtitle(of record: NetworkRecord) -> String {
        guard let host = URL(string: record.request.url)?.host, host.isEmpty == false else {
            return record.request.url
        }

        return host
    }

    /// Итог, метод и длительность запроса
    nonisolated static func badges(
        of record: NetworkRecord,
        slowThreshold: TimeInterval,
        locale: Locale?
    ) -> [LogRow.Badges.Item] {
        var badges = [
            LogRow.Badges.Item(
                text: StatusFormatter(status: record.status, locale: locale).title,
                tone: LogRow.Props.outcomeTone(of: record),
                monospaced: false
            )
        ]

        if record.request.method.isEmpty == false {
            badges.append(
                LogRow.Badges.Item(
                    text: record.request.method,
                    tone: LogRow.Badges.Tone.neutral,
                    monospaced: true
                )
            )
        }

        if let duration = record.duration {
            badges.append(
                LogRow.Badges.Item(
                    text: DurationFormatter(duration: duration, locale: locale).short,
                    tone: LogRow.Props.durationTone(duration, slowThreshold: slowThreshold),
                    monospaced: false
                )
            )
        }

        return badges
    }

    /// Тон итога совпадает с уровнем статуса ядра
    nonisolated static func outcomeTone(of record: NetworkRecord) -> LogRow.Badges.Tone {
        switch record.status.level {
        case .debug:
            return LogRow.Badges.Tone.neutral

        case .info:
            return LogRow.Badges.Tone.success

        case .warning:
            return LogRow.Badges.Tone.warning

        case .error:
            return LogRow.Badges.Tone.error
        }
    }

    /// Тон длительности: предупреждение от порога, ошибка от трёх порогов
    nonisolated static func durationTone(
        _ duration: TimeInterval,
        slowThreshold: TimeInterval
    ) -> LogRow.Badges.Tone {
        if duration >= slowThreshold * Constants.errorMultiplier {
            return LogRow.Badges.Tone.error
        }

        if duration >= slowThreshold {
            return LogRow.Badges.Tone.warning
        }

        return LogRow.Badges.Tone.neutral
    }
}

// MARK: - Константы

private extension LogRow.Props {
    enum Constants {
        /// Заголовок запроса без пути
        static let root = "/"

        /// Разделитель пути и query
        static let querySeparator = "?"

        /// Во сколько порогов длительность становится ошибкой
        static let errorMultiplier = 3.0
    }
}
#endif
