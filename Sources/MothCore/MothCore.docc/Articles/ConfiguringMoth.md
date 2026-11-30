# Configuring Moth

Choose the storage, limits, masking, sinks and time zone once, when you create `Moth`.

Русская версия: <doc:ConfiguringMoth-ru>

## Overview

```swift
let moth = Moth(configuration: Moth.Configuration(
    storage: .sqlite(),
    retention: LogRetention(maxAge: .days(3), maxSize: .megabytes(20)),
    minimumLevel: .debug,
    masking: Moth.Masking(
        keys: ["password", "token"],
        headers: Moth.Masking.defaultHeaders.union(["x-api-key"])
    ),
    sinks: [OSLogSink()],
    categories: ["payments", "auth"],
    launchInfo: ["environment": "staging"],
    slowRequestThreshold: 2,
    timeZone: TimeZone(identifier: "Europe/Moscow")!
))
```

- `storage`: SQLite on disk or a journal in memory.
- `retention`: how long entries live and how large the journal can grow, see ``LogRetention``.
- `minimumLevel`: entries below this level are dropped.
- `masking`: keys and headers whose values are hidden before storage.
- `sinks`: receivers of every entry, for example the system console.
- `categories`: your categories, shown in the viewer settings before their first entry.
- `launchInfo`: app values added to the launch entry next to the OS, device, version and build.
- `slowRequestThreshold`: requests slower than this, in seconds, are marked as slow.
- `timeZone`: time zone of the viewer and the HTML export.

## Settings in the Viewer

The configured retention and time zone are the starting point. Testers can change them in the
viewer settings, and their choice is saved on the device.

## Masking

`Moth.Masking.defaultHeaders` hides `authorization`, `cookie` and `set-cookie`. Your own
`headers` replace them, so build on `defaultHeaders` to keep them.

## Custom Sinks

A sink receives every entry after masking:

```swift
struct CrashlyticsSink: LogSink {
    func receive(_ entry: LogEntry) {
        // Crashlytics.crashlytics().log("[\(entry.category)] \(entry.message)")
    }
}
```

The sink follows the storage switch of each category. Give it its own ``LogOutput`` to get a
separate switch in the viewer settings.
