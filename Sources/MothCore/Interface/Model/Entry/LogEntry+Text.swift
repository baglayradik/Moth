import Foundation

extension LogEntry {
    /// One-line summary of the entry, for a network exchange its method, path, status and duration
    public var summary: String {
        return self.summary(network: self.network)
    }

    /// Duration as whole milliseconds
    static func durationText(_ duration: TimeInterval) -> String {
        let milliseconds = Int((duration * Constants.millisecondsInSecond).rounded())

        return String(milliseconds) + Constants.millisecondsSuffix
    }

    /// Console text: category and summary, then the payload or network details line by line
    public var consoleText: String {
        // Decodes the network record once for both the summary and the details
        let network = self.network
        let header = Constants.categoryOpening + self.category.rawValue
            + Constants.categoryClosing + self.summary(network: network)

        guard let network else {
            let payloadLines = self.payloadText.map { text in return [text] } ?? []

            return ([header] + payloadLines).joined(separator: Constants.lineBreak)
        }

        return ([header] + LogEntry.networkLines(network)).joined(separator: Constants.lineBreak)
    }

    /// Payload for the console: text as is, anything else as compact JSON
    var payloadText: String? {
        guard let value = self.payload?.value else {
            return nil
        }

        if case let LogValue.string(text) = value {
            return text
        }

        guard let data = try? JSONEncoder.moth().encode(value) else {
            return nil
        }

        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Summary

private extension LogEntry {
    /// Summary built from an already decoded network record
    func summary(network: NetworkRecord?) -> String {
        guard let network else {
            return self.message
        }

        return LogEntry.networkSummary(network)
    }

    /// Network summary: method, path, status and, for a received status code, duration
    static func networkSummary(_ network: NetworkRecord) -> String {
        let request = network.request
        let path = LogEntry.path(of: request.url)
        let prefix = request.method + Constants.messageSeparator + path + Constants.arrow

        switch network.status {
        case let .success(code), let .warning(code), let .serverError(code):
            let duration = network.duration.map { duration in
                return Constants.durationSeparator + LogEntry.durationText(duration)
            }

            return prefix + String(code) + (duration ?? String())

        case .noResponse:
            return prefix + Constants.noResponse

        case .decodingFailure:
            return prefix + Constants.decodingFailed
        }
    }

    /// URL path for the summary, the root for a URL without a path
    static func path(of url: String) -> String {
        guard let path = URLComponents(string: url)?.path else {
            return url
        }

        return path.isEmpty ? Constants.rootPath : path
    }
}

// MARK: - Network details

private extension LogEntry {
    /// Network record lines: request, response, errors and durations
    static func networkLines(_ network: NetworkRecord) -> [String] {
        return
            LogEntry.requestLines(network.request) +
            (network.response.map(LogEntry.responseLines) ?? []) +
            LogEntry.problemLines(network) +
            LogEntry.durationLines(network)
    }

    /// Request lines: method with URL, headers and body
    static func requestLines(_ request: NetworkRecord.Request) -> [String] {
        let headers = LogEntry.headerLines(request.headers)

        return
            [request.method + Constants.messageSeparator + request.url] +
            LogEntry.sectionLines(Constants.requestHeaders, headers) +
            LogEntry.sectionLines(Constants.requestBody, LogEntry.bodyLines(request.body))
    }

    /// Response lines: status code, headers and body
    static func responseLines(_ response: NetworkRecord.Response) -> [String] {
        let headers = LogEntry.headerLines(response.headers)

        return
            [Constants.statusLabel + String(response.statusCode)] +
            LogEntry.sectionLines(Constants.responseHeaders, headers) +
            LogEntry.sectionLines(Constants.responseBody, LogEntry.bodyLines(response.body))
    }

    /// Lines of the decoding error and the transport failure, when present
    static func problemLines(_ network: NetworkRecord) -> [String] {
        let decodingError = network.response?.decodingError.map { error in
            return Constants.decodingErrorLabel + error
        }

        let failure = network.failure.map { failure in
            let parts = [failure.domain, String(failure.code), failure.message]

            return Constants.failureLabel + parts.joined(separator: Constants.messageSeparator)
        }

        return [decodingError, failure].compactMap { line in return line }
    }

    /// Lines of the exchange and parsing durations, when measured
    static func durationLines(_ network: NetworkRecord) -> [String] {
        let duration = network.duration.map { duration in
            return Constants.durationLabel + LogEntry.durationText(duration)
        }

        let serialization = network.serializationDuration.map { duration in
            return Constants.serializationLabel + LogEntry.durationText(duration)
        }

        return [duration, serialization].compactMap { line in return line }
    }

    /// Section label and its indented lines, an empty section is omitted
    static func sectionLines(_ label: String, _ content: [String]) -> [String] {
        guard content.isEmpty == false else {
            return []
        }

        return [label] + content.map { line in return Constants.indent + line }
    }

    /// Headers as "name: value" lines sorted by name, ignoring case
    static func headerLines(_ headers: [String: String]) -> [String] {
        return headers
            .sorted { lhs, rhs in return lhs.key.lowercased() < rhs.key.lowercased() }
            .map { pair in return pair.key + Constants.valueSeparator + pair.value }
    }

    /// Trimmed body lines
    static func bodyLines(_ body: String?) -> [String] {
        let text = body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? String()

        guard text.isEmpty == false else {
            return []
        }

        return text
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map(String.init)
    }
}

// MARK: - Constants

private extension LogEntry {
    enum Constants {
        /// Opening of the category in a console line
        static let categoryOpening = "["

        /// Closing of the category in a console line
        static let categoryClosing = "] "

        /// Path of a URL without a path
        static let rootPath = "/"

        /// Line separator
        static let lineBreak = "\n"

        /// Separator between a key and a value
        static let valueSeparator = ": "

        /// Indent of lines inside a section
        static let indent = "    "

        /// Separator between status and duration in the summary
        static let durationSeparator = " · "

        /// Milliseconds in a second
        static let millisecondsInSecond: TimeInterval = 1000

        /// Milliseconds suffix
        static let millisecondsSuffix = " ms"

        /// Arrow between the path and the status in the summary
        static let arrow = " → "

        /// Space between parts of a line, such as the method and the URL
        static let messageSeparator = " "

        /// Request headers label
        static let requestHeaders = "Request headers:"

        /// Request body label
        static let requestBody = "Request body:"

        /// Response headers label
        static let responseHeaders = "Response headers:"

        /// Response body label
        static let responseBody = "Response body:"

        /// Status code label
        static let statusLabel = "Status: "

        /// Decoding error label
        static let decodingErrorLabel = "Decoding error: "

        /// Transport failure label
        static let failureLabel = "Failure: "

        /// Exchange duration label
        static let durationLabel = "Duration: "

        /// Serialization duration label
        static let serializationLabel = "Serialization: "

        /// Status of an exchange without a response
        static let noResponse = "no response"

        /// Status of an exchange whose response failed to decode
        static let decodingFailed = "decoding failed"
    }
}
