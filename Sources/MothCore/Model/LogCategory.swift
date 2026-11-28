/// Произвольная категория, которая группирует записи лога, есть набор встроенных
public struct LogCategory: RawRepresentable, Hashable, Sendable {
    /// Имя категории
    public let rawValue: String

    /// Создаёт категорию из имени
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Создаёт категорию из имени без метки
    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}

// MARK: - Оттенок

extension LogCategory {
    /// Оттенок цвета категории в градусах, считается как catColor в шаблоне HTML
    public var hue: Double {
        let hash = self.rawValue.unicodeScalars.reduce(Constants.hashSeed) { hash, scalar in
            return hash &* Constants.hashFactor &+ scalar.value
        }

        return Double(hash % Constants.hueDegrees)
    }
}

// MARK: - Встроенные категории

extension LogCategory {
    /// Общая категория
    public static let general = LogCategory("general")

    /// Сетевые обмены
    public static let network = LogCategory("network")

    /// События аналитики
    public static let analytics = LogCategory("analytics")

    /// Переходы между экранами
    public static let navigation = LogCategory("navigation")

    /// Push-уведомления
    public static let push = LogCategory("push")

    /// Диплинки
    public static let deeplink = LogCategory("deeplink")

    /// Жизненный цикл приложения
    public static let lifecycle = LogCategory("lifecycle")

    /// Категории, поставляемые с библиотекой
    public static let builtIn: [LogCategory] = [
        .general,
        .network,
        .analytics,
        .navigation,
        .push,
        .deeplink,
        .lifecycle,
    ]
}

// MARK: - ExpressibleByStringLiteral

extension LogCategory: ExpressibleByStringLiteral {
    /// Создаёт категорию из строкового литерала
    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

// MARK: - CustomStringConvertible

extension LogCategory: CustomStringConvertible {
    /// Имя категории как текстовое описание
    public var description: String {
        return self.rawValue
    }
}

// MARK: - Codable

extension LogCategory: Codable {
    /// Декодирует категорию из строки
    public init(from decoder: any Decoder) throws {
        self.rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    /// Кодирует категорию в строку
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()

        try container.encode(self.rawValue)
    }
}

// MARK: - Константы

private extension LogCategory {
    enum Constants {
        /// Начальное значение хеша оттенка
        static let hashSeed = UInt32(5381)

        /// Множитель хеша оттенка
        static let hashFactor = UInt32(33)

        /// Число градусов в круге оттенков
        static let hueDegrees = UInt32(360)
    }
}
