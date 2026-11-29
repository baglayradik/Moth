# Reading and Exporting

Count and read entries, export the journal and clear it.

Русская версия: <doc:ReadingAndExporting-ru>

## Read

```swift
let errors = try await moth.count(matching: LogQuery(levels: [.error]))
let recent = try await moth.entries(matching: LogQuery(launchID: moth.launchID, limit: 20))
```

``LogQuery`` filters by level, category, text, launch, time and duration. `entries` loads the
whole selection into memory, so set `limit` for large journals.

## Export

```swift
let html = try await moth.export(.html)
let jsonl = try await moth.export(.jsonl, matching: LogQuery(categories: [.network]))
```

The HTML file opens in any browser and has the same filters as the viewer. JSONL has one entry
per line.

## Clear

```swift
try await moth.clear()
```

Clear the journal on sign-out so the next user does not see it.
