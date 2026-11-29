# Чтение и выгрузка

Считайте и читайте записи, выгружайте журнал и очищайте его.

English version: <doc:ReadingAndExporting>

## Чтение

```swift
let errors = try await moth.count(matching: LogQuery(levels: [.error]))
let recent = try await moth.entries(matching: LogQuery(launchID: moth.launchID, limit: 20))
```

``LogQuery`` фильтрует по уровню, категории, тексту, запуску, времени и длительности. `entries`
загружает всю выборку в память, поэтому для большого журнала задайте `limit`.

## Выгрузка

```swift
let html = try await moth.export(.html)
let jsonl = try await moth.export(.jsonl, matching: LogQuery(categories: [.network]))
```

HTML открывается в любом браузере, в нём те же фильтры, что в просмотрщике. В JSONL каждая
запись — отдельная строка.

## Очистка

```swift
try await moth.clear()
```

Очищайте журнал при выходе из аккаунта, чтобы следующий пользователь его не увидел.
