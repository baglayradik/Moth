#if os(iOS)
import Foundation

/// Форматтер длительности запроса
struct DurationFormatter {
    /// Длительность в секундах
    private let duration: TimeInterval

    /// Язык и формат чисел, nil – язык приложения и регион устройства
    private let locale: Locale?

    /// Создаёт форматтер длительности
    init(duration: TimeInterval, locale: Locale? = nil) {
        self.duration = duration
        self.locale = locale
    }

    /// До секунды миллисекунды, дальше секунды, единица после округления: `80 мс`, `1,50 с`
    var short: String {
        let milliseconds = (self.duration * Constants.millisecondsInSecond).rounded()

        guard milliseconds < Constants.millisecondsInSecond else {
            return String(
                format: self.text(Constants.secondsKey),
                locale: self.numbers,
                self.duration
            )
        }

        return String(
            format: self.text(Constants.millisecondsKey),
            locale: self.numbers,
            Int(milliseconds)
        )
    }
}

// MARK: - Длинные периоды

extension DurationFormatter {
    /// Период в часах, минутах и секундах, не больше двух единиц: `45 с`, `5 мин`, `1 ч 20 мин`
    var span: String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar(identifier: Calendar.Identifier.gregorian)
        calendar.locale = self.locale ?? Strings.locale
        formatter.calendar = calendar
        formatter.unitsStyle = DateComponentsFormatter.UnitsStyle.short
        formatter.allowedUnits = [
            NSCalendar.Unit.day,
            NSCalendar.Unit.hour,
            NSCalendar.Unit.minute,
            NSCalendar.Unit.second
        ]
        formatter.maximumUnitCount = Constants.spanUnitCount

        return formatter.string(from: self.duration) ?? String()
    }

    /// Период полными словами в днях и часах, не больше двух единиц: `7 дней`, `1 день 12 часов`
    var full: String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar(identifier: Calendar.Identifier.gregorian)
        calendar.locale = self.locale ?? Strings.locale
        formatter.calendar = calendar
        formatter.unitsStyle = DateComponentsFormatter.UnitsStyle.full
        formatter.allowedUnits = [NSCalendar.Unit.day, NSCalendar.Unit.hour, NSCalendar.Unit.minute]
        formatter.maximumUnitCount = Constants.spanUnitCount

        return formatter.string(from: self.duration) ?? String()
    }
}

// MARK: - Помощники

private extension DurationFormatter {
    /// Формат чисел: локаль форматтера или текущая
    var numbers: Locale {
        return self.locale ?? Locale.current
    }

    /// Строка на языке форматтера
    func text(_ key: String) -> String {
        guard let locale = self.locale else {
            return Strings.text(key)
        }

        return Strings.text(key, locale: locale)
    }
}

// MARK: - Константы

private extension DurationFormatter {
    enum Constants {
        /// Миллисекунд в секунде
        static let millisecondsInSecond = 1000.0

        /// Ключ формата миллисекунд
        static let millisecondsKey = "duration.milliseconds"

        /// Ключ формата секунд
        static let secondsKey = "duration.seconds"

        /// Сколько единиц времени показывает длинный период
        static let spanUnitCount = 2
    }
}
#endif
