# Модули фич и тесты

Передавайте в модули фич протоколы, а не `Moth`, и подменяйте их в тестах.

English version: <doc:FeatureModulesAndTests>

## Обзор

`Moth` реализует два протокола:

- ``LogWriter`` пишет записи и сетевые обмены.
- ``LogReader`` считает, читает, очищает и выгружает журнал.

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

## Подделки

Подделке достаточно реализовать требования протокола. Сокращения вроде `info(_:)` и `export(_:)`
приходят из расширений протокола и вызывают эти требования:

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

## Настоящий журнал в памяти

Если нужно проверить, что записано, используйте `Moth` с хранилищем в памяти и прочитайте записи:

```swift
let moth = Moth(configuration: Moth.Configuration(storage: .inMemory(limit: 100), sinks: []))
PaymentService(log: moth).pay()

let messages = try await moth.entries().map(\.message)
```
