# Показ просмотрщика

Покажите журнал из SwiftUI или UIKit.

English version: <doc:PresentingTheViewer>

## SwiftUI

```swift
import MothCore
import MothUI

.sheet(isPresented: $isLogPresented) {
    MothView(moth: moth, onDismiss: { isLogPresented = false })
}
```

Без `onDismiss` у просмотрщика нет кнопки закрытия, так удобно открывать его переходом в навигации.

## UIKit

```swift
present(MothViewController(moth: moth), animated: true)
```

Кнопка × закрывает контроллер. Чтобы узнать, что просмотрщик закрыли, передайте `onDismiss`:

```swift
MothViewController(moth: moth, onDismiss: { coordinator.finish() })
```

Модуль на Swift 5, который создаёт контроллер вне `@MainActor`, импортирует MothUI с
`@preconcurrency`:

```swift
@preconcurrency import MothUI
```

## Где открывать

Спрячьте просмотрщик в отладочное меню, скрытый жест или встряхивание и уберите его из релизной
сборки, если тестировщикам он там не нужен.
