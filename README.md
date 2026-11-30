# Moth

[![CI](https://github.com/baglayradik/Moth/actions/workflows/ci.yml/badge.svg)](https://github.com/baglayradik/Moth/actions/workflows/ci.yml)
[![Swift versions](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fbaglayradik%2FMoth%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/baglayradik/Moth)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fbaglayradik%2FMoth%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/baglayradik/Moth)
[![License](https://img.shields.io/github/license/baglayradik/Moth)](LICENSE)

Moth is a logging library for Swift apps. It stores a structured journal on the device (SQLite or
memory), masks sensitive data, forwards entries to your own sinks, exports to HTML and JSONL, and
ships a SwiftUI viewer so testers can read and share the log inside the app.

- iOS 15+ and macOS 12+ (`MothUI` is iOS only), Swift 6 tools.
- Two products: `MothCore` (logging) and `MothUI` (ready-made viewer screens).

<p align="center">
  <img src=".github/images/feed.png" width="200" alt="Log feed with a problems banner and level badges">
  <img src=".github/images/detail.png" width="200" alt="Network request with masked values">
  <img src=".github/images/filters.png" width="200" alt="Category filter with entry counts">
  <img src=".github/images/settings.png" width="200" alt="Viewer settings">
</p>

## Installation

Swift Package Manager, package name `Moth`:

```swift
.package(url: "https://github.com/baglayradik/Moth.git", from: "1.0.0")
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

moth.info("Opened screen", category: .navigation, payload: #"{"screen":"Home"}"#)
moth.error("Payment failed", category: "payments")

// Network traffic from your URLSession layer
moth.network(request: request, response: response, body: data, duration: 0.42)
```

Show the journal in SwiftUI:

```swift
.sheet(isPresented: $isLogPresented) {
    MothView(moth: moth, onDismiss: { isLogPresented = false })
}
```

or in UIKit (the × button, labelled "Close", dismisses the controller):

```swift
present(MothViewController(moth: moth), animated: true)
```

### Features and tests

Give feature modules the protocols they need instead of `Moth`: `LogWriter` to write entries,
`LogReader` to count, clear and export them.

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

```swift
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

In tests pass fakes that implement the protocol requirements (three for `LogWriter`, four for
`LogReader`), or a real `Moth` with `.inMemory` storage and read its entries back.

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
    retention: LogRetention(maxAge: .days(3), maxSize: .megabytes(20)),
    minimumLevel: .debug,
    masking: Moth.Masking(
        keys: ["password", "token"],
        headers: Moth.Masking.defaultHeaders.union(["x-api-key"])
    ),
    sinks: [OSLogSink()],
    categories: ["payments", "auth"],                   // shown in the settings screen
    launchInfo: ["environment": "staging"],             // shown in the launch card
    slowRequestThreshold: 2,                            // seconds
    timeZone: TimeZone(identifier: "Europe/Moscow")!    // time in the viewer and HTML export
))

moth.info("Order created", category: "payments", payload: Order(id: "42", total: 9.99))
moth.info("Push received", category: .push, payload: #"{"id":"7"}"#)   // JSON text, shown as a tree
```

Defaults: SQLite, 7 days and 50 MB, level `info`, `OSLogSink`, the device time zone.

The configured retention and time zone are the starting point. Testers can change the age and
size limits in the viewer settings, the choice is saved on the device and applied right away.
The same screen switches the time zone of the feed, the entry screen and the HTML export between
the configured one, the system one and UTC.

Masking hides the values of the listed `keys` (query, forms, JSON payloads) and `headers`.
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
let errors = try await moth.count(matching: LogQuery(levels: [.error]))
let entries = try await moth.entries(matching: LogQuery(launchID: moth.launchID, limit: 20))

// Attach the journal to a support ticket
let html = try await moth.export(.html)
let jsonl = try await moth.export(.jsonl, matching: LogQuery(categories: [.network]))

// Clear the journal, for example on sign-out
try await moth.clear()
```

`entries` loads the whole selection into memory: use `limit` for large journals.

## Theme

`MothTheme` holds `colors` and `fonts`. Start from `.system` and change what you need:

```swift
var theme = MothTheme.system
theme.colors.accent = Color(UIColor { traits in
    traits.userInterfaceStyle == .dark ? .systemTeal : .systemIndigo
})
theme.fonts = .custom(regular: "Inter-Regular", semibold: "Inter-SemiBold", monospaced: "Menlo-Regular")

MothView(moth: moth, theme: theme)
```

The default colors are a grey screen with white cards. Besides `accent`, `background` and
`surface`, `MothTheme.Colors` has `success` and `onAccent`, and `MothTheme.Fonts` has `subheadline`.

`accent` fills the active elements: the selected filter, the "↑ N new" pill, toggles and the
activity bars. Navigation bar buttons, alerts and menus keep your app's tint.

Each row has a stripe and a subtitle in its category color. Built-in categories have system
colors, others get a color from `LogCategory.hue`, the same as in the HTML export:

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

New cases in public enums (`NetworkStatus`, `LogExportFormat`) are not a major
change. Add `@unknown default` to every `switch` over them.

## Demo

`Demo/` holds a ready-to-run iOS app with a seeded journal, live entries and a custom theme. Open
`Demo/MothDemo.xcodeproj` in Xcode, pick a simulator and run the `MothDemo` scheme.

## License

MIT, see [LICENSE](LICENSE).
