# Moth

Moth is a logging library for Swift apps. It stores a structured journal on the device (SQLite or
memory), masks sensitive data, forwards entries to your own sinks, exports to HTML and JSONL, and
ships a SwiftUI viewer so testers can read and share the log inside the app.

- iOS 15+ and macOS 12+ (`MothUI` is iOS only), Swift 6 tools.
- Two products: `MothCore` (logging) and `MothUI` (ready-made viewer screens).

## Installation

Swift Package Manager, package name `Moth`:

```swift
.package(url: "https://github.com/<owner>/Moth.git", from: "1.0.0")
```

Add `MothCore` and, if you want the viewer, `MothUI` to your target dependencies.
`MothUI` does **not** re-export the core, so import both:

```swift
import MothCore
import MothUI
```

## Quick start

```swift
let moth = Moth()

moth.info("Opened screen", category: .navigation, metadata: ["screen": "Home"])
moth.error("Payment failed", category: "payments")

// Network traffic from your URLSession layer
moth.network(request: request, response: response, body: data, duration: 0.42)
```

Show the journal in SwiftUI:

```swift
.sheet(isPresented: $isLogPresented) {
    MothView(store: moth, onDismiss: { isLogPresented = false })
}
```

or in UIKit (the × button, labelled "Close", dismisses the controller):

```swift
present(MothViewController(store: moth), animated: true)
```

### Features and tests

`Moth` conforms to two protocols. Give feature modules a `LogWriter`, the viewer takes a
`LogStore`:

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
```

In tests pass a fake that implements the three `LogWriter` requirements, or a real `Moth`
with `.inMemory` storage and read its entries back.

## Configuration

Everything is set once through `Moth.Configuration`:

```swift
struct Order: LogPayload {
    static let kind = "order"
    let id: String
    let total: Double
}

let moth = Moth(configuration: Moth.Configuration(
    storage: .sqlite(),                                 // or .inMemory(limit: 1_000)
    retention: LogRetention(maxAge: 3 * 24 * 3600, maxSize: 20 * 1024 * 1024),
    minimumLevel: .debug,
    masking: Moth.Masking(
        keys: ["password", "token"],
        headers: Moth.Masking.defaultHeaders.union(["x-api-key"])
    ),
    sinks: [OSLogSink()],
    categories: ["payments", "auth"],                   // shown in the settings screen
    launchMetadata: ["build": "1234"],
    slowRequestThreshold: 2,                            // seconds
    timeZone: TimeZone(identifier: "Europe/Moscow")!    // time in the viewer and HTML export
))

moth.info("Order created", category: "payments", payload: Order(id: "42", total: 9.99))
```

Defaults: SQLite, 7 days and 50 MB, level `info`, `OSLogSink`, the device time zone.

The configured retention and time zone are the starting point. Testers can change the age and
size limits in the viewer settings, the choice is saved on the device and applied right away.
The same screen switches the time zone of the feed, the entry screen and the HTML export between
the configured one, the system one and UTC. Both are available in code too:

```swift
await moth.setRetention(LogRetention(maxAge: 24 * 3600, maxSize: 10 * 1024 * 1024))
let used = await moth.storageSize()                     // bytes, nil for in-memory storage
moth.setTimeZone(TimeZone(identifier: "UTC")!)
```

Masking hides the values of the listed `keys` (metadata, query, forms, JSON) and `headers`.
`Moth.Masking.defaultHeaders` are `authorization`, `cookie` and `set-cookie`. Passing your own
`headers` replaces them, so build on `defaultHeaders` as above to keep them. Pass `masking: nil`
to turn masking off.

`slowRequestThreshold` must be finite and greater than 0, otherwise the default (1 second) is used.

### Custom sinks

A sink receives every entry after masking and truncation. This is a sketch: it needs the
Crashlytics SDK, which Moth does not depend on.

```swift
struct CrashlyticsSink: LogSink {
    func receive(_ entry: LogEntry) {
        // Crashlytics.crashlytics().log("[\(entry.category)] \(entry.message)")
    }
}
```

The default `output` is `.storage`, so the sink follows the per-category storage setting.
Define your own `LogOutput(rawValue:)` to give a sink its own switch in the settings screen.

## Reading and exporting

```swift
let page = try await moth.page(matching: LogQuery(problemsOnly: true), limit: 50)
let summary = try await moth.summary(bucketCount: 60)  // at most 60 buckets, fewer for short periods
let launches = try await moth.launches()
let version: String? = launches.first?.appVersion         // nil without a value in Info.plist

// A slow subscriber keeps only the newest 100 events
for await change in moth.changes {
    switch change {
    case .appended(let entry): print(entry.message)
    case .cleared: print("cleared")
    @unknown default: break
    }
}

let html = try await moth.export(.html)
let jsonl = try await moth.export(.jsonl, matching: LogQuery(categories: [.network]))
```

## Theme

`MothTheme` holds `colors` and `fonts`. Start from `.system` and change what you need:

```swift
var theme = MothTheme.system
theme.colors.accent = Color(UIColor { traits in
    traits.userInterfaceStyle == .dark ? .systemTeal : .systemIndigo
})
theme.fonts = .custom(regular: "Inter-Regular", semibold: "Inter-SemiBold", monospaced: "Menlo-Regular")

MothView(store: moth, theme: theme)
```

The default colours are a grey screen with white cards. Besides `accent`, `background` and
`surface`, `MothTheme.Colors` has `success` and `onAccent`, and `MothTheme.Fonts` has `subheadline`.

`accent` fills the active elements: the selected filter, the "↑ N new" pill, toggles and the
activity bars. Navigation bar buttons, alerts and menus keep your app's tint.

Each row has a stripe and a subtitle in its category colour. Built-in categories have system
colours, others get a colour from `LogCategory.hue`, the same as in the HTML export:

```swift
var colors = MothTheme.Colors.system
colors.categories[LogCategory("payments")] = .purple
```

## The viewer

- The list never jumps under your finger: live updates do not move it, a "↑ N new" pill appears
  instead.
- A banner at the top counts errors and slow requests of the current launch.
- Filters are capsules at the top of the list, search sits in the bottom bar next to the "…" menu.
- On iOS 26 the bars and chips use Liquid Glass, on iOS 15–25 a material fallback.
- Liquid Glass appears when the host app builds with Xcode 26 or later, older toolchains get the
  material look.
- Texts are in English and Russian. The viewer and the HTML export use the language your app runs
  in, not the device language; any other language falls back to English.

## Compatibility

New cases in public enums (`LogChange`, `NetworkStatus`, `LogExportFormat`) are not a major
change. Add `@unknown default` to every `switch` over them.

## Demo

`Demo/` holds a ready-to-run iOS app with a seeded journal, live entries and a custom theme. Open
`Demo/MothDemo.xcodeproj` in Xcode, pick a simulator and run the `MothDemo` scheme.

## License

MIT, see [LICENSE](LICENSE).
