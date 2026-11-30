# Getting Started

Add Moth to the app, write the first entries and show the journal.

Русская версия: <doc:GettingStarted-ru>

## Add the Package

```swift
.package(url: "https://github.com/baglayradik/Moth.git", from: "1.0.0")
```

Add `MothCore` to your target, and `MothUI` if you want the viewer. `MothUI` does not re-export
the core, so import both where you show the journal.

## Create the Logger

Create one `Moth` when the app starts and keep it for the whole session:

```swift
let moth = Moth()
```

The default journal is SQLite, keeps 7 days and up to 50 MB, and starts from the `info` level.
See <doc:ConfiguringMoth> to change that.

## Write Entries

```swift
moth.info("Opened screen", category: .navigation, payload: #"{"screen":"Home"}"#)
moth.error("Payment failed", category: "payments")
moth.network(request: request, response: response, body: data, duration: 0.42)
```

Pass ``LogWriter`` to feature modules instead of `Moth`, see <doc:FeatureModulesAndTests>.

## Show the Journal

```swift
import MothUI

.sheet(isPresented: $isLogPresented) {
    MothView(moth: moth, onDismiss: { isLogPresented = false })
}
```

In UIKit present `MothViewController(moth: moth)`.
