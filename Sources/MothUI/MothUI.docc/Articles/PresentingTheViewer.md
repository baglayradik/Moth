# Presenting the Viewer

Show the journal from SwiftUI or UIKit.

Русская версия: <doc:PresentingTheViewer-ru>

## SwiftUI

```swift
import MothCore
import MothUI

.sheet(isPresented: $isLogPresented) {
    MothView(moth: moth, onDismiss: { isLogPresented = false })
}
```

Without `onDismiss` the viewer has no close button, which fits a navigation push.

## UIKit

```swift
present(MothViewController(moth: moth), animated: true)
```

The × button dismisses the controller. Pass `onDismiss` to know when the viewer is closed:

```swift
MothViewController(moth: moth, onDismiss: { coordinator.finish() })
```

A Swift 5 module that creates the controller outside `@MainActor` imports MothUI with
`@preconcurrency`:

```swift
@preconcurrency import MothUI
```

## Where to Open It

Put the viewer behind a debug menu, a hidden gesture or a shake, and keep it out of release builds
if testers should not see it there.
