# Feature Modules and Tests

Give feature modules the protocols they need instead of `Moth` and replace them in tests.

Русская версия: <doc:FeatureModulesAndTests-ru>

## Overview

`Moth` conforms to two protocols:

- ``LogWriter`` writes entries and network records.
- ``LogReader`` counts, reads, clears and exports the journal.

```swift
final class PaymentService {
    private let log: any LogWriter

    init(log: any LogWriter) {
        self.log = log
    }

    func pay() {
        self.log.info("Payment started", category: "payments")
    }
}

final class SupportService {
    private let logs: any LogReader

    init(logs: any LogReader) {
        self.logs = logs
    }

    func attachment() async throws -> Data {
        return try await self.logs.export(.html)
    }
}
```

## Fakes

A fake implements only the protocol requirements. Shortcuts such as `info(_:)` and `export(_:)`
come from protocol extensions and call the requirements:

```swift
final class FakeLogWriter: LogWriter, @unchecked Sendable {
    var messages: [String] = []

    func log(
        _ level: LogLevel,
        _ message: String,
        category: LogCategory,
        metadata: [String: String],
        payload: (any LogPayload)?,
        source: LogSource
    ) {
        self.messages.append(message)
    }

    func network(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: (any Error)?,
        duration: TimeInterval?,
        serializationDuration: TimeInterval?,
        source: LogSource
    ) {}

    func networkDecodingFailed(
        request: URLRequest,
        response: HTTPURLResponse?,
        body: Data?,
        error: any Error,
        duration: TimeInterval?,
        source: LogSource
    ) {}
}
```

## A Real Journal in Memory

When you want to check what was written, use `Moth` with storage in memory and read it back:

```swift
let moth = Moth(configuration: Moth.Configuration(storage: .inMemory(limit: 100), sinks: []))
PaymentService(log: moth).pay()

let messages = try await moth.entries().map(\.message)
```
