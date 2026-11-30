#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Bottom bar

extension FeedScreen {
    /// Search field in a glass capsule and a round "…" button above the feed fade
    var bottomBar: some View {
        return HStack(spacing: Constants.spacing) {
            self.searchField
            self.moreMenu
        }
        .padding(.horizontal, Constants.inset)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
        .background(self.fade)
    }

    /// Clears the log and shows an error as a feed alert
    func clearJournal() {
        Task {
            do {
                try await self.model.clearJournal()
            } catch {
                self.model.errorText = error.localizedDescription
            }
        }
    }
}

// MARK: - Flag-driven navigation

extension View {
    /// Flag-driven navigation: navigationDestination on iOS 16 and later, a hidden link on iOS 15
    @ViewBuilder
    func mothNavigationDestination<Destination: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        if #available(iOS 16, *) {
            self.navigationDestination(isPresented: isPresented, destination: destination)
        } else {
            self.background(
                NavigationLink(destination: destination(), isActive: isPresented) {
                    EmptyView()
                }
                .hidden()
            )
        }
    }
}

// MARK: - Parts

private extension FeedScreen {
    /// Search field for the model text with a clear button
    var searchField: some View {
        return HStack(spacing: Constants.searchSpacing) {
            Image(systemName: Constants.searchIcon)
                .foregroundColor(self.theme.colors.secondaryText)

            TextField(Strings.text(Constants.searchKey), text: self.$model.searchText)
                .foregroundColor(self.theme.colors.primaryText)
                .disableAutocorrection(true)
                .textInputAutocapitalization(TextInputAutocapitalization.never)
                .submitLabel(SubmitLabel.search)

            if self.model.searchText.isEmpty == false {
                Button {
                    self.model.searchText = String()
                } label: {
                    Image(systemName: Constants.clearSearchIcon)
                        .foregroundColor(self.theme.colors.secondaryText)
                }
                .accessibilityLabel(Text(verbatim: Strings.text(Constants.clearSearchKey)))
            }
        }
        .font(self.theme.fonts.body)
        .padding(.horizontal, Constants.searchPadding)
        .frame(minHeight: Constants.height)
        .mothGlass(in: Capsule())
    }

    /// Round "…" button with order, settings and log clearing
    var moreMenu: some View {
        return Menu {
            Picker(selection: self.$model.order) {
                Text(verbatim: Strings.text(Constants.newestKey)).tag(LogOrder.newestFirst)
                Text(verbatim: Strings.text(Constants.oldestKey)).tag(LogOrder.oldestFirst)
            } label: {
                Label(Strings.text(Constants.orderKey), systemImage: Constants.orderIcon)
            }
            // Order is a submenu with an icon like its siblings so item titles line up
            .pickerStyle(MenuPickerStyle())

            Button {
                self.isSettingsPresented = true
            } label: {
                Label(Strings.text(Constants.settingsKey), systemImage: Constants.settingsIcon)
            }

            Divider()

            Button(role: ButtonRole.destructive) {
                self.isClearConfirmationPresented = true
            } label: {
                Label(Strings.text(Constants.clearKey), systemImage: Constants.clearIcon)
            }
        } label: {
            Image(systemName: Constants.moreIcon)
                .font(self.theme.fonts.body.weight(Font.Weight.semibold))
                .foregroundColor(self.theme.colors.primaryText)
                .frame(width: Constants.height, height: Constants.height)
                .mothGlass(in: Circle())
        }
        .accessibilityLabel(Text(verbatim: Strings.text(Constants.menuKey)))
    }

    /// Feed fade to the background color under the bar
    var fade: some View {
        let background = self.theme.colors.background

        return LinearGradient(
            colors: [background.opacity(.zero), background],
            startPoint: UnitPoint.top,
            endPoint: UnitPoint.bottom
        )
        .padding(.top, -Constants.fadeExtent)
        .ignoresSafeArea(edges: Edge.Set.bottom)
        .allowsHitTesting(false)
    }
}

// MARK: - Constants

private extension FeedScreen {
    enum Constants {
        /// Search field placeholder key
        static let searchKey = "feed.search"

        /// Clear search accessibility label key
        static let clearSearchKey = "feed.search.clear"

        /// "…" button accessibility label key
        static let menuKey = "feed.menu"

        /// Order picker key
        static let orderKey = "feed.order"

        /// "Newest first" order key
        static let newestKey = "feed.order.newest"

        /// "Oldest first" order key
        static let oldestKey = "feed.order.oldest"

        /// Settings item key
        static let settingsKey = "feed.settings"

        /// Clear log key
        static let clearKey = "feed.clear"

        /// Search icon
        static let searchIcon = "magnifyingglass"

        /// Clear search icon
        static let clearSearchIcon = "xmark.circle.fill"

        /// "…" button icon
        static let moreIcon = "ellipsis"

        /// Settings icon
        static let settingsIcon = "gearshape"

        /// Entry order icon
        static let orderIcon = "arrow.up.arrow.down"

        /// Clear log icon
        static let clearIcon = "trash"

        /// Field height and button diameter
        static let height: CGFloat = 50

        /// Spacing between the field and the button
        static let spacing: CGFloat = 10

        /// Spacing between the icon and the field text
        static let searchSpacing: CGFloat = 8

        /// Horizontal padding inside the field
        static let searchPadding: CGFloat = 18

        /// Bar side margins
        static let inset: CGFloat = 16

        /// Bar top padding
        static let topPadding: CGFloat = 8

        /// Bar padding above the bottom safe area edge
        static let bottomPadding: CGFloat = 8

        /// How far the fade rises above the bar
        static let fadeExtent: CGFloat = 40
    }
}
#endif
