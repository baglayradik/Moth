# ``MothUI``

Ready-made screens to read, filter and share the Moth journal inside the app.

## Overview

`MothUI` shows the journal of a `Moth` logger: a feed with filters and search, entry and request
screens, settings and export. Testers open it from a debug menu or a shake gesture.

```swift
.sheet(isPresented: $isLogPresented) {
    MothView(moth: moth, onDismiss: { isLogPresented = false })
}
```

## Topics

### Essentials

- <doc:PresentingTheViewer>
- <doc:ViewerFeatures>
- ``MothView``
- ``MothViewController``

### Appearance

- <doc:Theming>
- ``MothTheme``

### Документация на русском

- <doc:PresentingTheViewer-ru>
- <doc:ViewerFeatures-ru>
- <doc:Theming-ru>
