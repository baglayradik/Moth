# ``MothCore``

Structured logging for Swift apps with a journal on the device, masking, custom sinks and export.

## Overview

`Moth` writes entries to SQLite or memory, hides sensitive values and keeps the journal within
the limits you set. Feature modules write through ``LogWriter`` and read through ``LogReader``,
so you can pass a fake in tests. The `MothUI` product shows the journal inside the app.

```swift
let moth = Moth()

moth.info("Opened screen", category: .navigation)
moth.network(request: request, response: response, body: data, duration: 0.42)
```

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:ConfiguringMoth>
- <doc:FeatureModulesAndTests>

### Writing Entries

- ``Moth``
- ``LogWriter``
- ``LogLevel``
- ``LogCategory``
- ``LogPayload``
- ``LogSource``

### Network

- <doc:NetworkLogging>
- ``NetworkRecord``
- ``NetworkStatus``

### Reading and Exporting

- <doc:ReadingAndExporting>
- ``LogReader``
- ``LogQuery``
- ``LogOrder``
- ``LogEntry``
- ``LogExportFormat``

### Configuration

- ``LogRetention``
- ``LogSink``
- ``OSLogSink``
- ``LogOutput``

### Payload Values

- ``AnyLogPayload``
- ``JSONValue``

### Документация на русском

- <doc:GettingStarted-ru>
- <doc:ConfiguringMoth-ru>
- <doc:FeatureModulesAndTests-ru>
- <doc:NetworkLogging-ru>
- <doc:ReadingAndExporting-ru>
