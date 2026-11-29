# Theming

Match the viewer to your app with colors and fonts.

Русская версия: <doc:Theming-ru>

## Overview

``MothTheme`` holds `colors` and `fonts`. Start from `.system` and change what you need:

```swift
var theme = MothTheme.system
theme.colors.accent = .indigo
theme.fonts = .custom(regular: "Inter-Regular", semibold: "Inter-SemiBold", monospaced: "Menlo-Regular")

MothView(moth: moth, theme: theme)
```

## Accent

`accent` fills the active elements: the selected filter, the "↑ N new" pill, toggles and the
activity bars. Navigation bar buttons, alerts and menus keep your app's tint.

## Category Colors

Each row has a stripe in its category color. Built-in categories have system colors, yours get
a color from their name, the same as in the HTML export. Set your own:

```swift
theme.colors.categories[LogCategory("payments")] = .purple
```
