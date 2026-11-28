/// Произвольное JSON-значение, в которое сводится любая полезная нагрузка
public enum JSONValue: Hashable, Sendable {
    /// Пустое значение null
    case null

    /// Логическое значение
    case bool(Bool)

    /// Целое число без потери точности
    case int(Int64)

    /// Дробное число
    case double(Double)

    /// Строка
    case string(String)

    /// Массив значений
    case array([JSONValue])

    /// Объект с ключами-строками
    case object([String: JSONValue])
}

// MARK: - Codable

extension JSONValue: Codable {
    /// Декодирует значение, подбирая первый подходящий тип
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()

        // Цепочки ?? ленивые и идут до первой удачи, их две, иначе Xcode не успевает вывести тип
        let scalar: JSONValue? = (container.decodeNil() ? JSONValue.null : nil)
            ?? (try? container.decode(Bool.self)).map(JSONValue.bool)
            ?? (try? container.decode(Int64.self)).map(JSONValue.int)
      
        let value: JSONValue? = scalar
            ?? (try? container.decode(Double.self)).map(JSONValue.double)
            ?? (try? container.decode(String.self)).map(JSONValue.string)
            ?? (try? container.decode([JSONValue].self)).map(JSONValue.array)

        self = try value ?? JSONValue.object(container.decode([String: JSONValue].self))
    }

    /// Кодирует значение в том виде, в каком оно хранится
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()

        switch self {
        case .null:
            try container.encodeNil()

        case let .bool(value):
            try container.encode(value)

        case let .int(value):
            try container.encode(value)

        case let .double(value):
            try container.encode(value)

        case let .string(value):
            try container.encode(value)

        case let .array(value):
            try container.encode(value)

        case let .object(value):
            try container.encode(value)
        }
    }
}

// MARK: - Обход дерева

extension JSONValue {
    /// Строковые значения на любой глубине, без ключей объектов
    var stringLeaves: [String] {
        switch self {
        case let .string(value):
            return [value]

        case let .array(values):
            return values.flatMap(\.stringLeaves)

        case let .object(values):
            return values.values.flatMap(\.stringLeaves)

        case .null, .bool, .int, .double:
            return []
        }
    }
}
