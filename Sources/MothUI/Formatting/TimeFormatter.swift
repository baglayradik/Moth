#if os(iOS)
import Foundation

/// Форматтер времени записей и меток полосы в заданном часовом поясе
@MainActor
struct TimeFormatter {
    /// Дата для форматирования
    private let date: Date

    /// Часовой пояс, в котором показывается время
    private let timeZone: TimeZone

    /// Создаёт форматтер времени
    init(date: Date, timeZone: TimeZone) {
        self.date = date
        self.timeZone = timeZone
    }

    /// Время записи с миллисекундами в фиксированном формате: `20:59:19.456`
    var entry: String {
        return self.format(.entry)
    }

    /// Только время по настройкам устройства: `20:59:19`
    var time: String {
        return self.format(.time)
    }

    /// Дата и время по настройкам устройства: `28.11.2026, 20:59:19`
    var dateTime: String {
        return self.format(.dateTime)
    }

    /// Дата и время без секунд по настройкам устройства: `28.11.2026, 20:59`
    var dateShortTime: String {
        return self.format(.dateShortTime)
    }

    /// Только дата по настройкам устройства: `28.11.2026`
    var day: String {
        return self.format(.day)
    }
}

// MARK: - FormatStyle

extension TimeFormatter {
    enum FormatStyle: Hashable {
        /// Время записи с миллисекундами: `20:59:19.456`
        case entry

        /// Только время: `20:59:19`
        case time

        /// Дата и время: `28.11.2026, 20:59:19`
        case dateTime

        /// Дата и время без секунд: `28.11.2026, 20:59`
        case dateShortTime

        /// Только дата: `28.11.2026`
        case day
    }
}

// MARK: - Помощники

private extension TimeFormatter {
    /// Ключ форматтера в кэше: стиль и часовой пояс
    struct Key: Hashable {
        /// Стиль форматирования
        let formatStyle: FormatStyle

        /// Часовой пояс
        let timeZone: TimeZone
    }

    /// Форматтеры по стилю и часовому поясу, создаются один раз, их создание дорогое
    static var formatters: [Key: DateFormatter] = [:]

    /// Форматирует дату в заданном стиле
    func format(_ formatStyle: FormatStyle) -> String {
        let key = Key(formatStyle: formatStyle, timeZone: self.timeZone)

        if let formatter = TimeFormatter.formatters[key] {
            return formatter.string(from: self.date)
        }

        let formatter = TimeFormatter.makeFormatter(formatStyle)
        formatter.timeZone = self.timeZone
        TimeFormatter.formatters[key] = formatter

        return formatter.string(from: self.date)
    }

    /// Новый форматтер стиля в часовом поясе устройства
    static func makeFormatter(_ formatStyle: FormatStyle) -> DateFormatter {
        let formatter = DateFormatter()

        switch formatStyle {
        case .entry:
            formatter.locale = Locale(identifier: Constants.posixLocale)
            formatter.dateFormat = Constants.entryFormat

        case .time:
            formatter.dateStyle = DateFormatter.Style.none
            formatter.timeStyle = DateFormatter.Style.medium

        case .dateTime:
            formatter.dateStyle = DateFormatter.Style.short
            formatter.timeStyle = DateFormatter.Style.medium

        case .dateShortTime:
            formatter.dateStyle = DateFormatter.Style.short
            formatter.timeStyle = DateFormatter.Style.short

        case .day:
            formatter.dateStyle = DateFormatter.Style.short
            formatter.timeStyle = DateFormatter.Style.none
        }

        return formatter
    }
}

// MARK: - Константы

private extension TimeFormatter {
    enum Constants {
        /// Фиксированная локаль, чтобы формат не зависел от настроек
        static let posixLocale = "en_US_POSIX"

        /// Формат времени записи
        static let entryFormat = "HH:mm:ss.SSS"
    }
}
#endif
