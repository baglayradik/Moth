import Foundation

/// Payload of an entry as its kind and JSON value, independent of the model type
public struct AnyLogPayload: Hashable, Sendable, Codable {
    /// Name of the payload kind
    public let kind: String

    /// Model as a JSON value
    public let value: LogValue

    /// Wraps a model into a JSON value, a string with a JSON object or array becomes a JSON tree
    public init<P: LogPayload>(_ payload: P) {
        if let text = payload as? String, let tree = AnyLogPayload.jsonTree(from: text) {
            self.kind = LogValue.kind
            self.value = tree
            return
        }

        self.kind = P.kind
        self.value = AnyLogPayload.jsonValue(of: payload)
    }

    /// Создаёт нагрузку из готового вида и JSON-значения
    init(kind: String, value: LogValue) {
        self.kind = kind
        self.value = value
    }

    /// Decodes the payload back into a model of the given type
    public func decoded<P: LogPayload>(as type: P.Type) -> P? {
        guard self.kind == P.kind else {
            return nil
        }

        guard let data = try? JSONEncoder.moth().encode(self.value) else {
            return nil
        }

        return try? JSONDecoder.moth().decode(P.self, from: data)
    }
}

// MARK: - Преобразование

private extension AnyLogPayload {
    /// Переводит модель в JSON-значение, модель, которая не кодируется, становится null
    static func jsonValue<P: Encodable>(of payload: P) -> LogValue {
        // Например, Double со значением NaN или бесконечностью не кодируется в JSON
        guard
            let data = try? JSONEncoder.moth().encode(payload),
            let value = try? JSONDecoder.moth().decode(LogValue.self, from: data)
        else {
            return LogValue.null
        }

        return value
    }

    /// Разбирает строку в JSON, только объект или массив, остальное – nil
    static func jsonTree(from text: String) -> LogValue? {
        let data = Data(text.utf8)

        guard let value = try? JSONDecoder.moth().decode(LogValue.self, from: data) else {
            return nil
        }

        switch value {
        case .object, .array:
            return value

        case .null, .bool, .int, .double, .string:
            return nil
        }
    }
}
