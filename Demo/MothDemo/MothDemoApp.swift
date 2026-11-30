import SwiftUI
import MothCore
import MothUI

/// Moth demo app with a log opened from the start screen
@main
struct MothDemoApp: App {
    /// Log that masks keys and authorization headers
    private let moth = Moth(configuration: Moth.Configuration(
        masking: Moth.Masking(
            keys: Constants.maskedKeys,
            headers: Moth.Masking.defaultHeaders
        )
    ))

    /// Scene with the root screen
    var body: some Scene {
        WindowGroup {
            DemoRootView(moth: self.moth)
        }
    }
}

/// Start screen with a button that opens the log
struct DemoRootView: View {
    /// Log the demo shows
    let moth: Moth

    /// Whether the log is shown
    @State private var isLogPresented = false

    /// Start screen
    var body: some View {
        VStack(spacing: Constants.spacing) {
            Text(Constants.title)
                .font(Font.largeTitle.bold())

            Button(Constants.openButton) {
                self.isLogPresented = true
            }
            .buttonStyle(.borderedProminent)
        }
        .sheet(isPresented: self.$isLogPresented) {
            MothView(
                moth: self.moth,
                onDismiss: { self.isLogPresented = false }
            )
        }
        .task {
            DemoSeed.seed(self.moth)
            await DemoSeed.runLive(self.moth)
        }
    }
}

// MARK: - Constants

private extension MothDemoApp {
    enum Constants {
        /// Query and JSON keys whose values are masked
        static let maskedKeys: Set<String> = ["password", "phone", "token"]
    }
}

private extension DemoRootView {
    enum Constants {
        /// Spacing between start screen elements
        static let spacing: CGFloat = 16

        /// Start screen title
        static let title = String(localized: "Moth Demo")

        /// Label of the button that opens the log
        static let openButton = String(localized: "Open logs")
    }
}
