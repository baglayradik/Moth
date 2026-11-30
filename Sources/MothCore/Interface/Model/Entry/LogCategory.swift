/// Category that groups log entries, with a set of built-in ones
public struct LogCategory: RawRepresentable, Hashable, Sendable {
    /// Name of the category
    public let rawValue: String

    /// Creates a category with the given name
    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

// MARK: - Hue

extension LogCategory {
    /// Hue of the category color in degrees, derived from its name
    public var hue: Double {
        let hash = self.rawValue.unicodeScalars.reduce(Constants.hashSeed) { hash, scalar in
            return hash &* Constants.hashFactor &+ scalar.value
        }

        return Double(hash % Constants.hueDegrees)
    }
}

// MARK: - Built-in categories

extension LogCategory {
    /// General entries
    public static let general = LogCategory(rawValue: "general")

    /// Network exchanges
    public static let network = LogCategory(rawValue: "network")

    /// Analytics events
    public static let analytics = LogCategory(rawValue: "analytics")

    /// Screen transitions
    public static let navigation = LogCategory(rawValue: "navigation")

    /// Push notifications
    public static let push = LogCategory(rawValue: "push")

    /// Deep links
    public static let deeplink = LogCategory(rawValue: "deeplink")

    /// App lifecycle
    public static let lifecycle = LogCategory(rawValue: "lifecycle")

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

// MARK: - Constants

private extension LogCategory {
    enum Constants {
        /// Initial value of the hue hash
        static let hashSeed = UInt32(5381)

        /// Multiplier of the hue hash
        static let hashFactor = UInt32(33)

        /// Number of degrees in the hue circle
        static let hueDegrees = UInt32(360)
    }
}
