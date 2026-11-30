/// Category that groups log entries, with a set of built-in ones
public struct LogCategory: RawRepresentable, Hashable, Sendable {
    /// Name of the category
    public let rawValue: String

    /// Creates a category with the given name
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Creates a category with the given name, without an argument label
    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}

// MARK: - Оттенок

extension LogCategory {
    /// Hue of the category color in degrees, derived from its name
    public var hue: Double {
        let hash = self.rawValue.unicodeScalars.reduce(Constants.hashSeed) { hash, scalar in
            return hash &* Constants.hashFactor &+ scalar.value
        }

        return Double(hash % Constants.hueDegrees)
    }
}

// MARK: - Встроенные категории

extension LogCategory {
    /// General entries
    public static let general = LogCategory("general")

    /// Network exchanges
    public static let network = LogCategory("network")

    /// Analytics events
    public static let analytics = LogCategory("analytics")

    /// Screen transitions
    public static let navigation = LogCategory("navigation")

    /// Push notifications
    public static let push = LogCategory("push")

    /// Deep links
    public static let deeplink = LogCategory("deeplink")

    /// App lifecycle
    public static let lifecycle = LogCategory("lifecycle")

    /// Categories that ship with the library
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
    /// Creates a category from a string literal
    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

// MARK: - CustomStringConvertible

extension LogCategory: CustomStringConvertible {
    /// Name of the category
    public var description: String {
        return self.rawValue
    }
}

// MARK: - Codable

extension LogCategory: Codable {
    /// Decodes the category from a string
    public init(from decoder: any Decoder) throws {
        self.rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    /// Encodes the category as a string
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
