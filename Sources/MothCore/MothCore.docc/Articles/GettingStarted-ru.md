# Начало работы

Подключите Moth, запишите первые записи и покажите журнал.

English version: <doc:GettingStarted>

## Подключение пакета

```swift
.package(url: "https://github.com/baglayradik/Moth.git", from: "1.0.0")
```

Добавьте в цель `MothCore`, а для просмотрщика ещё и `MothUI`. `MothUI` не реэкспортирует ядро,
поэтому там, где показываете журнал, импортируйте оба модуля.

## Создание логгера

Создайте один `Moth` при старте приложения и держите его всю сессию:

```swift
let moth = Moth()
```

По умолчанию журнал хранится в SQLite, держит 7 дней и до 50 МБ и пишет записи от уровня `info`.
Как это изменить — в статье <doc:ConfiguringMoth-ru>.

## Запись

```swift
moth.info("Opened screen", category: .navigation, payload: #"{"screen":"Home"}"#)
moth.error("Payment failed", category: "payments")
moth.network(request: request, response: response, body: data, duration: 0.42)
```

В модули фич передавайте ``LogWriter``, а не `Moth`, подробнее — <doc:FeatureModulesAndTests-ru>.

## Показ журнала

```swift
import MothUI

.sheet(isPresented: $isLogPresented) {
    MothView(moth: moth, onDismiss: { isLogPresented = false })
}
```

В UIKit покажите `MothViewController(moth: moth)`.
