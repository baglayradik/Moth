import Foundation
import Testing
@testable import MothCore

/// Writer stub that records calls to the protocol requirements
private final class StubLogWriter: LogWriter {
    /// Entry from a log call
    struct Entry: Equatable {
        /// Entry level
        let level: LogLevel

        /// Entry text
        let message: String

        /// Entry category
        let category: LogCategory

        /// Call site
        let source: LogSource
    }

    /// Entries from log calls
    let entries = Locked<[Entry]>([])

    /// Request URLs from network and networkDecodingFailed calls
    let requests = Locked<[URL?]>([])

    /// Records the entry
    func log(
        level: LogLevel,
        message: String,
        category: LogCategory,
        payload: (any LogPayload)?,
        source: LogSource
    ) {
        let entry = Entry(level: level, message: message, category: category, source: source)

        self.entries.withLock { entries in
            entries.append(entry)
        }
    }

    /// Records the request URL
    func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?,
        source: LogSource
    ) {
        self.requests.withLock { requests in
            requests.append(request.url)
        }
    }

    /// Records the request URL
    func networkDecodingFailed(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: any Error,
        duration: TimeInterval?,
        source: LogSource
    ) {
        self.requests.withLock { requests in
            requests.append(request.url)
        }
    }
}

/// Tests of LogWriter convenience methods on a stub
struct LogWriterTests {
    /// Convenience method passes the level, text, category and user call site
    @Test("info on the stub → info entry with the call site in the test")
    func infoForwardsCallerSource() {
        let writer: any LogWriter = StubLogWriter()
        let line = #line + 1
        writer.info("Paid", category: Constants.payments)

        let entries = (writer as? StubLogWriter)?.entries.withLock { entries in
            return entries
        }

        #expect(entries == [
            StubLogWriter.Entry(
                level: LogLevel.info,
                message: "Paid",
                category: Constants.payments,
                source: LogSource(
                    file: #fileID,
                    function: "infoForwardsCallerSource()",
                    line: line
                )
            )
        ])
    }

    /// Convenience method levels match their names
    @Test("debug, warning, error → entries of their own levels")
    func levelMethodsUseTheirLevels() {
        let stub = StubLogWriter()
        let writer: any LogWriter = stub

        writer.debug("d")
        writer.warning("w")
        writer.error("e")

        let levels = stub.entries.withLock { entries in
            return entries.map(\.level)
        }

        #expect(levels == [LogLevel.debug, LogLevel.warning, LogLevel.error])
    }

    /// Network convenience methods reach the protocol requirements
    @Test("network and networkDecodingFailed → two requests in the stub")
    func networkMethodsReachRequirements() throws {
        let stub = StubLogWriter()
        let writer: any LogWriter = stub
        let url = try #require(URL(string: "https://api.test/v1/pay"))
        let request = URLRequest(url: url)

        writer.network(request: request, response: nil, body: nil)
        writer.networkDecodingFailed(
            request: request,
            response: nil,
            body: nil,
            error: URLError(URLError.Code.cannotDecodeContentData)
        )

        let requests = stub.requests.withLock { requests in
            return requests
        }

        #expect(requests == [url, url])
    }
}

// MARK: - Constants

private extension LogWriterTests {
    enum Constants {
        /// Payments category
        static let payments: LogCategory = "payments"
    }
}
