# Сетевые запросы

Пишите каждый запрос вместе с ответом, телом и длительностью из своего сетевого слоя.

English version: <doc:NetworkLogging>

## Запись запроса

```swift
let started = Date()
let (data, response) = try await session.data(for: request)

moth.network(
    request: request,
    response: response as? HTTPURLResponse,
    body: data,
    duration: Date().timeIntervalSince(started)
)
```

Если запрос упал без ответа, передайте `error`. Если ответ пришёл, но модель его не разобрала,
вызовите `networkDecodingFailed(request:response:body:error:)`.

## Уровни

Уровень записи берётся из ``NetworkStatus``:

| Статус | Уровень |
|---|---|
| 2xx | `info` |
| 3xx и 4xx | `warning` |
| 5xx, нет ответа, ошибка разбора | `error` |

## Что видно в просмотрщике

- Запросы дольше `slowRequestThreshold` из конфигурации помечаются медленными.
- Замаскированные заголовки, параметры адреса и ключи JSON скрыты в просмотрщике и в выгрузке.
- У каждого запроса есть команда cURL, её можно скопировать.
