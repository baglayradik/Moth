import Foundation

/// Скрывает персональные данные в записях лога по правилам маскирования
struct LogMasker: Sendable {
    /// Ключи для маскирования в нижнем регистре
    private let keys: Set<String>

    /// Заголовки для маскирования в нижнем регистре
    private let headers: Set<String>

    init(masking: Moth.Masking) {
        self.keys = Set(masking.keys.map { return $0.lowercased() })
        self.headers = Set(masking.headers.map { return $0.lowercased() })
    }

    /// Оставляет от значения три звёздочки и два последних символа, уже скрытое не меняет
    static func maskedValue(_ value: String) -> String {
        let maskedLength = Constants.mask.count + Constants.visibleSuffixLength

        if value.hasPrefix(Constants.mask), value.count <= maskedLength {
            return value
        }

        return Constants.mask + String(value.suffix(Constants.visibleSuffixLength))
    }

    /// Возвращает копию записи с замаскированными метаданными и полезной нагрузкой
    func mask(_ entry: LogEntry) -> LogEntry {
        var entry = entry
        entry.metadata = self.maskedMetadata(entry.metadata)

        // Общий проход по JSON сломал бы поля сетевой записи, поэтому у неё свои правила
        if let network = entry.network {
            entry.payload = AnyLogPayload(self.masked(network))
            return entry
        }

        entry.payload = entry.payload.map { payload in
            return AnyLogPayload(kind: payload.kind, value: self.maskedPayload(payload.value))
        }

        return entry
    }
}

// MARK: - Метаданные и ключи

private extension LogMasker {
    /// Маскирует значения метаданных по ключам
    func maskedMetadata(_ metadata: [String: String]) -> [String: String] {
        return metadata.reduce(into: [:]) { result, pair in
            result[pair.key] = self.isMaskedKey(pair.key)
                ? LogMasker.maskedValue(pair.value)
                : pair.value
        }
    }

    /// Проверяет ключ по правилам маскирования без учёта регистра
    func isMaskedKey(_ key: String) -> Bool {
        return self.keys.contains(key.lowercased())
    }

    /// Проверяет заголовок по правилам маскирования без учёта регистра
    func isMaskedHeader(_ name: String) -> Bool {
        return self.headers.contains(name.lowercased())
    }
}

// MARK: - Сетевая запись

private extension LogMasker {
    /// Маскирует URL, заголовки и тела сетевой записи
    func masked(_ network: NetworkRecord) -> NetworkRecord {
        let request = network.request

        let maskedRequest = NetworkRecord.Request(
            url: self.maskedURL(request.url),
            method: request.method,
            headers: self.maskedHeaders(request.headers),
            body: request.body.map { body in
                return self.maskedBody(body, headers: request.headers)
            }
        )

        let maskedResponse = network.response.map { response in
            return NetworkRecord.Response(
                statusCode: response.statusCode,
                headers: self.maskedHeaders(response.headers),
                body: response.body.map { body in
                    return self.maskedBody(body, headers: response.headers)
                },
                decodingError: response.decodingError
            )
        }

        return NetworkRecord(
            request: maskedRequest,
            response: maskedResponse,
            failure: network.failure,
            duration: network.duration,
            serializationDuration: network.serializationDuration
        )
    }

    /// Маскирует значения заголовков из правил маскирования
    func maskedHeaders(_ headers: [String: String]) -> [String: String] {
        return headers.reduce(into: [:]) { result, pair in
            result[pair.key] = self.isMaskedHeader(pair.key)
                ? LogMasker.maskedValue(pair.value)
                : pair.value
        }
    }

    /// Маскирует значения параметров query, URL без совпадений не пересобирается
    func maskedURL(_ url: String) -> String {
        guard
            var components = URLComponents(string: url),
            let items = components.queryItems,
            items.contains(where: { return self.isMaskedKey($0.name) })
        else {
            return url
        }

        components.queryItems = items.map { item in
            guard self.isMaskedKey(item.name), let value = item.value else {
                return item
            }

            return URLQueryItem(name: item.name, value: LogMasker.maskedValue(value))
        }

        return components.string ?? url
    }

    /// Маскирует тело как форму или как JSON по типу содержимого
    func maskedBody(_ body: String, headers: [String: String]) -> String {
        // URLSession сам ставит тип формы, поэтому у запроса без заголовка форма узнаётся по виду
        let isForm = LogMasker.contentType(headers).map { contentType in
            return contentType.hasPrefix(Constants.formContentType)
        } ?? LogMasker.looksLikeForm(body)

        return isForm ? self.maskedForm(body) : self.maskedJSON(body)
    }

    /// Тип содержимого из заголовков в нижнем регистре, без заголовка nil
    static func contentType(_ headers: [String: String]) -> String? {
        let header = headers.first { name, _ in
            return name.lowercased() == Constants.contentTypeHeader
        }

        return header?.value.lowercased()
    }

    /// Проверяет, что текст похож на форму: без пробелов, не JSON и в каждой паре есть «=»
    static func looksLikeForm(_ body: String) -> Bool {
        let isJSON = Constants.jsonPrefixes.contains { prefix in return body.hasPrefix(prefix) }
        let hasWhitespace = body.unicodeScalars.contains { scalar in
            return CharacterSet.whitespacesAndNewlines.contains(scalar)
        }

        guard body.isEmpty == false, isJSON == false, hasWhitespace == false else {
            return false
        }

        return body
            .split(separator: Constants.formPairSeparator, omittingEmptySubsequences: false)
            .allSatisfy { pair in return pair.contains(Constants.formValueSeparator) }
    }
}

// MARK: - Тело формы

private extension LogMasker {
    /// Маскирует значения формы по ключам, остальные пары не меняются побайтово
    func maskedForm(_ body: String) -> String {
        return body
            .split(separator: Constants.formPairSeparator, omittingEmptySubsequences: false)
            .map { return self.maskedFormPair(String($0)) }
            .joined(separator: String(Constants.formPairSeparator))
    }

    /// Маскирует значение одной пары формы, если её имя есть в правилах
    func maskedFormPair(_ pair: String) -> String {
        guard let separator = pair.firstIndex(of: Constants.formValueSeparator) else {
            return pair
        }

        let name = String(pair[..<separator])

        guard self.isMaskedKey(LogMasker.formDecoded(name)) else {
            return pair
        }

        let value = LogMasker.formDecoded(String(pair[pair.index(after: separator)...]))
        let maskedValue = LogMasker.maskedValue(value)
            .addingPercentEncoding(withAllowedCharacters: Constants.formAllowedCharacters)

        return name + String(Constants.formValueSeparator) + (maskedValue ?? String())
    }

    /// Декодирует имя или значение формы: плюс становится пробелом, проценты раскрываются
    static func formDecoded(_ text: String) -> String {
        let spaced = text.replacingOccurrences(of: Constants.formSpace, with: " ")

        return spaced.removingPercentEncoding ?? spaced
    }
}

// MARK: - JSON в теле

private extension LogMasker {
    /// Маскирует JSON-объект или массив в теле, остальной текст не меняется
    func maskedJSON(_ body: String) -> String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let isJSON = Constants.jsonPrefixes.contains { return trimmed.hasPrefix($0) }

        guard
            isJSON,
            let object = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8))
        else {
            return body
        }

        let data = try? JSONSerialization.data(
            withJSONObject: self.maskedJSONValue(object),
            options: [.sortedKeys, .withoutEscapingSlashes]
        )

        return data.map { return String(decoding: $0, as: UTF8.self) } ?? body
    }

    /// Рекурсивно маскирует значения под ключами из правил
    func maskedJSONValue(_ value: Any) -> Any {
        if let dictionary = value as? [String: Any] {
            return dictionary.reduce(into: [String: Any]()) { result, pair in
                result[pair.key] = self.isMaskedKey(pair.key)
                    ? self.maskedJSONLeaf(pair.value)
                    : self.maskedJSONValue(pair.value)
            }
        }

        if let array = value as? [Any] {
            return array.map(self.maskedJSONValue)
        }

        return value
    }

    /// Заменяет значение под маскируемым ключом строкой со звёздочками
    func maskedJSONLeaf(_ value: Any) -> Any {
        switch value {
        case let text as String:
            return LogMasker.maskedValue(text)

        case let number as NSNumber:
            // Булево из JSONSerialization тоже NSNumber, отличить его можно только по типу CF
            let isBool = CFGetTypeID(number) == CFBooleanGetTypeID()
            let text = isBool ? String(number.boolValue) : number.stringValue

            return LogMasker.maskedValue(text)

        case is [String: Any], is [Any]:
            return Constants.mask

        default:
            return value
        }
    }
}

// MARK: - Полезная нагрузка

private extension LogMasker {
    /// Рекурсивно маскирует значения полезной нагрузки под ключами из правил
    func maskedPayload(_ value: JSONValue) -> JSONValue {
        switch value {
        case let .array(values):
            return .array(values.map(self.maskedPayload))

        case let .object(values):
            return .object(values.reduce(into: [:]) { result, pair in
                result[pair.key] = self.isMaskedKey(pair.key)
                    ? self.maskedPayloadLeaf(pair.value)
                    : self.maskedPayload(pair.value)
            })

        case .null, .bool, .int, .double, .string:
            return value
        }
    }

    /// Заменяет значение полезной нагрузки под маскируемым ключом строкой со звёздочками
    func maskedPayloadLeaf(_ value: JSONValue) -> JSONValue {
        switch value {
        case let .string(text):
            return .string(LogMasker.maskedValue(text))

        case let .int(number):
            return .string(LogMasker.maskedValue(String(number)))

        case let .double(number):
            return .string(LogMasker.maskedValue(String(number)))

        case let .bool(flag):
            return .string(LogMasker.maskedValue(String(flag)))

        case .array, .object:
            return .string(Constants.mask)

        case .null:
            return value
        }
    }
}

// MARK: - Константы

private extension LogMasker {
    enum Constants {
        /// Замена скрытой части значения
        static let mask = "***"

        /// Сколько последних символов значения остаётся видно после маскирования
        static let visibleSuffixLength = 2

        /// Заголовок с типом тела запроса в нижнем регистре
        static let contentTypeHeader = "content-type"

        /// Тип тела HTML-формы
        static let formContentType = "application/x-www-form-urlencoded"

        /// Разделитель пар в теле формы
        static let formPairSeparator: Character = "&"

        /// Разделитель имени и значения в паре формы
        static let formValueSeparator: Character = "="

        /// Пробел в теле формы
        static let formSpace = "+"

        /// Символы, которые не кодируются в значении формы
        static let formAllowedCharacters = CharacterSet(
            charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~*"
        )

        /// Начало JSON-объекта и JSON-массива
        static let jsonPrefixes = ["{", "["]
    }
}
