# Оформление

Подстройте просмотрщик под приложение цветами и шрифтами.

English version: <doc:Theming>

## Обзор

В ``MothTheme`` есть `colors` и `fonts`. Начните с `.system` и поменяйте нужное:

```swift
var theme = MothTheme.system
theme.colors.accent = .indigo
theme.fonts = .custom(regular: "Inter-Regular", semibold: "Inter-SemiBold", monospaced: "Menlo-Regular")

MothView(moth: moth, theme: theme)
```

## Акцент

`accent` заливает активные элементы: выбранный фильтр, плашку «↑ N новых», переключатели и
столбики активности. Кнопки навигации, алерты и меню остаются в цвете вашего приложения.

## Цвета категорий

У каждой строки есть полоса цвета её категории. У встроенных категорий системные цвета, у ваших —
цвет по имени, такой же, как в HTML-выгрузке. Свой цвет задаётся так:

```swift
theme.colors.categories[LogCategory("payments")] = .purple
```
