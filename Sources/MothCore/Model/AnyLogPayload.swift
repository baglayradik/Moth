import Foundation

/// Полезная нагрузка записи в виде вида и JSON-значения, не зависящая от типа модели
public struct AnyLogPayload: Hashable, Sendable, Codable {
    /// Идентификатор вида нагрузки
    public let kind: String

    /// Модель в виде JSON-значения
    public let value: JSONValue

    /// Упаковывает модель в JSON-значение
    public init<P: LogPayload>(_ payload: P) {
        self.kind = P.kind
        self.value = AnyLogPayload.jsonValue(of: payload)
    }

    /// Создаёт нагрузку из готового вида и JSON-значения
    init(kind: String, value: JSONValue) {
        self.kind = kind
        self.value = value
    }

    /// Восстанавливает модель указанного типа из JSON, у записи другого вида результат nil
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
    static func jsonValue<P: Encodable>(of payload: P) -> JSONValue {
        // Например, Double со значением NaN или бесконечностью не кодируется в JSON
        guard
            let data = try? JSONEncoder.moth().encode(payload),
            let value = try? JSONDecoder.moth().decode(JSONValue.self, from: data)
        else {
            return JSONValue.null
        }

        return value
    }
}
