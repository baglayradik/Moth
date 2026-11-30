#if os(iOS)
import SwiftUI

// MARK: - Launch issues banner

extension FeedScreen {
    /// Banner with current launch errors and slow requests whose numbers are filter buttons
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

// MARK: - Helpers

private extension FeedScreen {
    /// Banner text with bold number buttons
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

    /// Banner link text used as the VoiceOver action name, nil if there is no such link
    func title(of link: FeedText.Link, in text: AttributedString) -> String? {
        let run = text.runs.first { run in
            return run.link.flatMap { url in return FeedText.Link(url: url) } == link
        }

        return run.map { run in return String(text[run.range].characters) }
    }

    /// Tapping a number in the banner enables its filter, other links open in the system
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
    /// VoiceOver action with the given name, the view is unchanged without a name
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

// MARK: - Constants

private extension FeedScreen {
    enum Constants {
        /// Banner icon
        static let icon = "exclamationmark.triangle"

        /// Banner side margins from the screen edges
        static let inset: CGFloat = 16

        /// Spacing between the icon and the text
        static let spacing: CGFloat = 10

        /// Horizontal text padding
        static let horizontalPadding: CGFloat = 13

        /// Vertical text padding
        static let verticalPadding: CGFloat = 11

        /// Warning color background opacity
        static let tintOpacity = 0.12

        /// Banner corner radius
        static let cornerRadius: CGFloat = 14
    }
}
#endif
