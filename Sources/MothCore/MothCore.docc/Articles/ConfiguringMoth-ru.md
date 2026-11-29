# Настройка

Хранилище, лимиты, маскирование, получатели и часовой пояс задаются один раз, при создании `Moth`.

English version: <doc:ConfiguringMoth>

## Обзор

```swift
let moth = Moth(configuration: Moth.Configuration(
    storage: .sqlite(),
    retention: LogRetention(maxAge: 3 * 24 * 3600, maxSize: 20 * 1024 * 1024),
    minimumLevel: .debug,
    masking: Moth.Masking(
        keys: ["password", "token"],
        headers: Moth.Masking.defaultHeaders.union(["x-api-key"])
    ),
    sinks: [OSLogSink()],
    categories: ["payments", "auth"],
    launchMetadata: ["build": "1234"],
    slowRequestThreshold: 2,
    timeZone: TimeZone(identifier: "Europe/Moscow")!
))
```

- `storage`: SQLite на диске или журнал в памяти.
- `retention`: сколько живут записи и до какого размера растёт журнал, см. ``LogRetention``.
- `minimumLevel`: записи ниже этого уровня не пишутся.
- `masking`: ключи и заголовки, значения которых скрываются до сохранения.
- `sinks`: получатели каждой записи, например системная консоль.
- `categories`: ваши категории, они видны в настройках просмотрщика ещё до первой записи.
- `launchMetadata`: значения, которые добавляются в запись о запуске.
- `slowRequestThreshold`: запросы дольше этого времени в секундах помечаются медленными.
- `timeZone`: часовой пояс просмотрщика и HTML-выгрузки.

## Настройки в просмотрщике

Лимиты и часовой пояс из конфигурации — начальные значения. Тестировщик может сменить их в
настройках просмотрщика, выбор сохраняется на устройстве.

## Маскирование

`Moth.Masking.defaultHeaders` скрывает `authorization`, `cookie` и `set-cookie`. Свои `headers`
заменяют их, поэтому собирайте список на основе `defaultHeaders`.

## Свои получатели

Получатель видит каждую запись после маскирования:

```swift
struct CrashlyticsSink: LogSink {
    func receive(_ entry: LogEntry) {
        // Crashlytics.crashlytics().log("[\(entry.category)] \(entry.message)")
    }
}
```

Получатель следует переключателю записи в журнал у каждой категории. Чтобы у него был свой
переключатель в настройках просмотрщика, задайте ему свой ``LogOutput``.
