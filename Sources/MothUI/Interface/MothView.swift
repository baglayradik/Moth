#if os(iOS)
import MothCore
import SwiftUI

/// Presents the journal viewer in SwiftUI
public struct MothView: View {
    /// Dismiss closure, nil if there is no close button
    let onDismiss: (() -> Void)?

    /// Appearance theme
    private let theme: MothTheme

    /// Feed model that lives as long as the view
    @StateObject private var model: FeedModel

    /// Creates the journal viewer for the given logger, with a close button that calls onDismiss
    public init(moth: Moth, theme: MothTheme = MothTheme.system, onDismiss: (() -> Void)? = nil) {
        self.init(store: moth, theme: theme, onDismiss: onDismiss)
    }

    /// Creates the viewer from the log's internal contract, a seam for tests and previews
    init(store: any LogStore, theme: MothTheme = MothTheme.system, onDismiss: (() -> Void)? = nil) {
        self._model = StateObject(wrappedValue: FeedModel(store: store))
        self.theme = theme
        self.onDismiss = onDismiss
    }

    /// Content of the viewer
    public var body: some View {
        return self.navigation
            .mothTheme(self.theme)
            .environment(\.mothTimeZone, self.model.timeZone)
            // The subscription lives while the log is open, opening an entry or settings keeps it
            .task {
                await self.model.start()
            }
            .onDisappear {
                self.model.stop()
            }
    }
}

// MARK: - Navigation

private extension MothView {
    /// Navigation stack: NavigationStack on iOS 16 and later, NavigationView on iOS 15
    @ViewBuilder var navigation: some View {
        if #available(iOS 16, *) {
            NavigationStack {
                self.feed
            }
        } else {
            NavigationView {
                self.feed
            }
            .navigationViewStyle(StackNavigationViewStyle())
        }
    }

    /// Log feed, the root of the navigation stack
    var feed: some View {
        return FeedScreen(model: self.model, onDone: self.onDismiss)
            // The viewer's navigation bar does not take the app's UIAppearance styling
            .background(NavigationBarReset())
    }
}

// MARK: - Previews

#if DEBUG
struct MothView_Previews: PreviewProvider {
    /// In-memory logger with regular and network entries
    private static let store: Moth = {
        let store = Moth(
            configuration: Moth.Configuration(
                storage: Moth.Storage.inMemory(limit: Constants.storageLimit),
                sinks: []
            )
        )

        store.info(Constants.eventMessage, category: LogCategory.analytics)
        store.info(Constants.screenMessage, category: LogCategory.navigation)
        store.warning(Constants.pushMessage, category: LogCategory.push)
        MothView_Previews.request(
            Constants.itemsPath,
            code: Constants.okStatus,
            duration: Constants.fastDuration,
            into: store
        )
        MothView_Previews.request(
            Constants.pagePath,
            code: Constants.notFoundStatus,
            duration: Constants.slowDuration,
            into: store
        )
        store.error(Constants.cardMessage, category: LogCategory.general)
        MothView_Previews.request(
            Constants.profilePath,
            code: nil,
            duration: Constants.timeoutDuration,
            into: store
        )
        MothView_Previews.request(
            Constants.loginPath,
            code: Constants.okStatus,
            duration: Constants.verySlowDuration,
            into: store
        )

        return store
    }()

    static var previews: some View {
        return ForEach(MothTheme.previewVariants, id: \.name) { variant in
            MothView(moth: MothView_Previews.store, theme: variant.theme, onDismiss: {})
                .preferredColorScheme(variant.scheme)
                .previewDisplayName(variant.name)
        }
    }
}

// MARK: - Helpers

private extension MothView_Previews {
    /// Writes a GET request with a response code, nil means a request without a response
    static func request(_ path: String, code: Int?, duration: TimeInterval, into store: Moth) {
        guard let url = URL(string: Constants.host + path) else {
            return
        }

        let response = code.flatMap { code in
            return HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)
        }

        store.network(
            request: URLRequest(url: url),
            response: response,
            body: nil,
            error: code == nil ? URLError(URLError.Code.timedOut) : nil,
            duration: duration
        )
    }
}

// MARK: - Constants

private extension MothView_Previews {
    enum Constants {
        /// Preview storage limit
        static let storageLimit = 1_000

        /// Server address of preview requests
        static let host = "https://api.example.com"

        /// Successful response code
        static let okStatus = 200

        /// Not found response code
        static let notFoundStatus = 404

        /// Duration of a fast request in seconds
        static let fastDuration: TimeInterval = 0.08

        /// Duration of a slow request in seconds, above the threshold
        static let slowDuration: TimeInterval = 1.88

        /// Duration of a very slow request in seconds, above three thresholds
        static let verySlowDuration: TimeInterval = 3.4

        /// Duration of a request without a response in seconds
        static let timeoutDuration: TimeInterval = 0.02

        /// Sign-in path
        static let loginPath = "/api/v1/login"

        /// Profile path
        static let profilePath = "/api/v1/profile"

        /// Path of the first list page
        static let itemsPath = "/api/v1/items?page=1"

        /// Path of a distant list page
        static let pagePath = "/api/v1/items?page=14"

        /// Analytics message
        static let eventMessage = "Event app_open"

        /// Navigation message
        static let screenMessage = "Opened screen Home"

        /// Warning message
        static let pushMessage = "Push token is not registered yet"

        /// Error message
        static let cardMessage = "Card validation failed"
    }
}
#endif
#endif
