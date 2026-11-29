# Network Logging

Write each request with its response, body and duration from your network layer.

Русская версия: <doc:NetworkLogging-ru>

## Write a Request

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

Pass `error` when the request failed without a response. When the response came but your model
could not decode it, call `networkDecodingFailed(request:response:body:error:)`.

## Levels

The level comes from the ``NetworkStatus`` of the record:

| Status | Level |
|---|---|
| 2xx | `info` |
| 3xx and 4xx | `warning` |
| 5xx, no response, decoding failure | `error` |

## What the Viewer Shows

- Requests slower than `slowRequestThreshold` from the configuration are marked as slow.
- Masked headers, query items and JSON keys are hidden in the viewer and in the export.
- Each request has a cURL command you can copy.
