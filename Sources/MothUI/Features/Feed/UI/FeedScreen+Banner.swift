#if os(iOS)
import SwiftUI

// MARK: - Баннер проблем запуска

extension FeedScreen {
    /// Баннер ошибок и медленных запросов текущего запуска, числа – кнопки фильтров
    @ViewBuilder var banner: some View {
        if let problems = self.model.launchProblems {
            let warning = self.theme.colors.levels.warning
            let text = self.bannerText(errors: problems.errors, slow: problems.slow)

            HStack(alignment: VerticalAlignment.top, spacing: Constants.spacing) {
                Image(systemName: Constants.icon)

                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: CGFloat.infinity, alignment: Alignment.leading)
            }
            .font(self.theme.fonts.subheadline.weight(Font.Weight.medium))
            .foregroundColor(warning)
            .tint(warning)
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.vertical, Constants.verticalPadding)
            .background(warning.opacity(Constants.tintOpacity))
            .background(self.theme.colors.surface)
            .cornerRadius(Constants.cornerRadius)
            .padding(.horizontal, Constants.inset)
            .environment(\.openURL, OpenURLAction { url in
                return self.openBannerLink(url)
            })
            .accessibilityElement(children: AccessibilityChildBehavior.combine)
            .mothAccessibilityAction(named: self.title(of: FeedText.Link.errors, in: text)) {
                self.model.showErrors()
            }
            .mothAccessibilityAction(named: self.title(of: FeedText.Link.slow, in: text)) {
                self.model.showSlow()
            }
        }
    }
}

// MARK: - Помощники

private extension FeedScreen {
    /// Текст баннера, числа-кнопки жирным
    func bannerText(errors: Int, slow: Int) -> AttributedString {
        var text = FeedText.banner(errors: errors, slow: slow)
        let links = text.runs.filter { run in return run.link != nil }.map { run in
            return run.range
        }

        for range in links {
            text[range].swiftUI.font = self.theme.fonts.subheadline.weight(Font.Weight.bold)
        }

        return text
    }

    /// Текст ссылки в баннере для имени действия VoiceOver, nil – такой ссылки нет
    func title(of link: FeedText.Link, in text: AttributedString) -> String? {
        let run = text.runs.first { run in
            return run.link.flatMap { url in return FeedText.Link(url: url) } == link
        }

        return run.map { run in return String(text[run.range].characters) }
    }

    /// Нажатие на число в баннере включает его фильтр, чужие ссылки открывает система
    func openBannerLink(_ url: URL) -> OpenURLAction.Result {
        switch FeedText.Link(url: url) {
        case FeedText.Link.errors?:
            self.model.showErrors()
            return OpenURLAction.Result.handled

        case FeedText.Link.slow?:
            self.model.showSlow()
            return OpenURLAction.Result.handled

        case nil:
            return OpenURLAction.Result.systemAction
        }
    }
}

private extension View {
    /// Действие VoiceOver с заданным именем, без имени вью не меняется
    @ViewBuilder
    func mothAccessibilityAction(
        named name: String?,
        _ action: @escaping () -> Void
    ) -> some View {
        if let name = name {
            self.accessibilityAction(named: Text(verbatim: name), action)
        } else {
            self
        }
    }
}

// MARK: - Константы

private extension FeedScreen {
    enum Constants {
        /// Значок баннера
        static let icon = "exclamationmark.triangle"

        /// Поля баннера по краям экрана
        static let inset: CGFloat = 16

        /// Расстояние между значком и текстом
        static let spacing: CGFloat = 10

        /// Горизонтальный отступ текста
        static let horizontalPadding: CGFloat = 13

        /// Вертикальный отступ текста
        static let verticalPadding: CGFloat = 11

        /// Прозрачность подложки цветом предупреждения
        static let tintOpacity = 0.12

        /// Скругление баннера
        static let cornerRadius: CGFloat = 14
    }
}
#endif
