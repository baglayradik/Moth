import Foundation

/// Single log entry
public struct LogEntry: Identifiable, Hashable, Sendable {
    /// Identifier of the entry
    public var id: UUID

    /// Time the entry was created
    public var date: Date

    /// Identifier of the app launch the entry was created in
    public var launchID: UUID

    /// Importance of the entry
    public var level: LogLevel

    /// Category of the entry, shown as its color in the viewer
    public var category: LogCategory

    /// Text of the entry
    public var message: String

    /// Extra key-value pairs
    public var metadata: [String: String]

    /// Place in code where the entry was created
    public var source: LogSource

    /// Attached app model
    public var payload: AnyLogPayload?

    /// Версия формата записи при сохранении
    static let formatVersion = 1

    /// Network record when the payload is a `NetworkRecord`
    public var network: NetworkRecord? {
        return self.payload?.decoded(as: NetworkRecord.self)
    }

    /// Whether the entry is a warning or an error
    public var isProblem: Bool {
        return self.level >= .warning
    }

    /// Creates a log entry
    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        launchID: UUID,
        level: LogLevel,
        category: LogCategory,
        message: String,
        metadata: [String: String] = [:],
        source: LogSource,
        payload: AnyLogPayload? = nil
    ) {
        self.id = id
        self.date = date
        self.launchID = launchID
        self.level = level
        self.category = category
        self.message = message
        self.metadata = metadata
        self.source = source
        self.payload = payload
    }
}

// MARK: - Codable

extension LogEntry: Codable {
    /// Ключи полей записи при кодировании
    private enum CodingKeys: String, CodingKey {
        case version
        case id
        case date
        case launchID
        case level
        case category
        case message
        case metadata
        case source
        case payload
    }

    /// Decodes an entry and rejects a format version newer than supported
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .version)

        guard version <= LogEntry.formatVersion else {
            throw DecodingError.dataCorruptedError(
                forKey: .version,
                in: container,
                debugDescription: Constants.unsupportedVersionMessage + String(version)
            )
        }

        self.id = try container.decode(UUID.self, forKey: .id)
        self.date = try container.decode(Date.self, forKey: .date)
        self.launchID = try container.decode(UUID.self, forKey: .launchID)
        self.level = try container.decode(LogLevel.self, forKey: .level)
        self.category = try container.decode(LogCategory.self, forKey: .category)
        self.message = try container.decode(String.self, forKey: .message)
        self.metadata = try container.decode([String: String].self, forKey: .metadata)
        self.source = try container.decode(LogSource.self, forKey: .source)
        self.payload = try container.decodeIfPresent(AnyLogPayload.self, forKey: .payload)
    }

    /// Encodes the entry along with its format version
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(LogEntry.formatVersion, forKey: .version)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.date, forKey: .date)
        try container.encode(self.launchID, forKey: .launchID)
        try container.encode(self.level, forKey: .level)
        try container.encode(self.category, forKey: .category)
        try container.encode(self.message, forKey: .message)
        try container.encode(self.metadata, forKey: .metadata)
        try container.encode(self.source, forKey: .source)
        try container.encodeIfPresent(self.payload, forKey: .payload)
    }
}

// MARK: - Константы

private extension LogEntry {
    enum Constants {
        /// Начало сообщения об ошибке для записи из более новой версии формата
        static let unsupportedVersionMessage = "Unsupported log entry format version "
    }
}
