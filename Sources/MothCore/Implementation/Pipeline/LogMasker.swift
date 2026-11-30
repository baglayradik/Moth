import Foundation

/// Hides personal data in log entries according to the masking rules
struct LogMasker: Sendable {
    /// Lowercased keys to mask
    private let keys: Set<String>

    /// Lowercased headers to mask
    private let headers: Set<String>

    init(masking: Moth.Masking) {
        self.keys = Set(masking.keys.map { return $0.lowercased() })
        self.headers = Set(masking.headers.map { return $0.lowercased() })
    }

    /// Turns a value into three asterisks and its last two characters, keeps masked values as is
    static func maskedValue(_ value: String) -> String {
        let maskedLength = Constants.mask.count + Constants.visibleSuffixLength

        if value.hasPrefix(Constants.mask), value.count <= maskedLength {
            return value
        }

        return Constants.mask + String(value.suffix(Constants.visibleSuffixLength))
    }

    /// Returns a copy of the entry with a masked payload
    func mask(_ entry: LogEntry) -> LogEntry {
        var entry = entry

        // A generic JSON pass would break network record fields, so they have their own rules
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

// MARK: - Keys

private extension LogMasker {
    /// Checks a key against the masking rules ignoring case
    func isMaskedKey(_ key: String) -> Bool {
        return self.keys.contains(key.lowercased())
    }

    /// Checks a header against the masking rules ignoring case
    func isMaskedHeader(_ name: String) -> Bool {
        return self.headers.contains(name.lowercased())
    }
}

// MARK: - Network record

private extension LogMasker {
    /// Masks the URL, headers and bodies of a network record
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

    /// Masks the values of headers from the masking rules
    func maskedHeaders(_ headers: [String: String]) -> [String: String] {
        return headers.reduce(into: [:]) { result, pair in
            result[pair.key] = self.isMaskedHeader(pair.key)
                ? LogMasker.maskedValue(pair.value)
                : pair.value
        }
    }

    /// Masks query parameter values, a URL without matches is not rebuilt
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

    /// Masks the body as a form or as JSON depending on the content type
    func maskedBody(_ body: String, headers: [String: String]) -> String {
        // URLSession sets the form type itself, so without the header a form is recognized by shape
        let isForm = LogMasker.contentType(headers).map { contentType in
            return contentType.hasPrefix(Constants.formContentType)
        } ?? LogMasker.looksLikeForm(body)

        return isForm ? self.maskedForm(body) : self.maskedJSON(body)
    }

    /// Lowercased content type from the headers, nil without the header
    static func contentType(_ headers: [String: String]) -> String? {
        let header = headers.first { name, _ in
            return name.lowercased() == Constants.contentTypeHeader
        }

        return header?.value.lowercased()
    }

    /// Checks that the text looks like a form: no whitespace, not JSON and every pair has "="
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

// MARK: - Form body

private extension LogMasker {
    /// Masks form values by key, other pairs stay byte for byte
    func maskedForm(_ body: String) -> String {
        return body
            .split(separator: Constants.formPairSeparator, omittingEmptySubsequences: false)
            .map { return self.maskedFormPair(String($0)) }
            .joined(separator: String(Constants.formPairSeparator))
    }

    /// Masks the value of one form pair if its name is in the rules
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

    /// Decodes a form name or value: plus becomes a space, percent escapes are decoded
    static func formDecoded(_ text: String) -> String {
        let spaced = text.replacingOccurrences(
            of: Constants.formSpace,
            with: Constants.decodedFormSpace
        )

        return spaced.removingPercentEncoding ?? spaced
    }
}

// MARK: - JSON body

private extension LogMasker {
    /// Masks a JSON object or array in the body, other text is unchanged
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

    /// Recursively masks values under keys from the rules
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

    /// Replaces a value under a masked key with an asterisk string
    func maskedJSONLeaf(_ value: Any) -> Any {
        switch value {
        case let text as String:
            return LogMasker.maskedValue(text)

        case let number as NSNumber:
            // A JSONSerialization boolean is also an NSNumber, only its CF type tells them apart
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

// MARK: - Payload

private extension LogMasker {
    /// Recursively masks payload values under keys from the rules
    func maskedPayload(_ value: LogValue) -> LogValue {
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

    /// Replaces a payload value under a masked key with an asterisk string
    func maskedPayloadLeaf(_ value: LogValue) -> LogValue {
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

// MARK: - Constants

private extension LogMasker {
    enum Constants {
        /// Replacement for the hidden part of a value
        static let mask = "***"

        /// Number of trailing characters left visible after masking
        static let visibleSuffixLength = 2

        /// Lowercased name of the body type header
        static let contentTypeHeader = "content-type"

        /// HTML form body type
        static let formContentType = "application/x-www-form-urlencoded"

        /// Separator of pairs in a form body
        static let formPairSeparator: Character = "&"

        /// Separator of name and value in a form pair
        static let formValueSeparator: Character = "="

        /// Space in a form body
        static let formSpace = "+"

        /// Space that a form plus decodes to
        static let decodedFormSpace = " "

        /// Characters that are not encoded in a form value
        static let formAllowedCharacters = CharacterSet(
            charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~*"
        )

        /// Start of a JSON object and a JSON array
        static let jsonPrefixes = ["{", "["]
    }
}
