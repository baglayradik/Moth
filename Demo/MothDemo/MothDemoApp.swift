import SwiftUI
import MothCore
import MothUI

/// Демо-приложение Moth с журналом, который открывается из стартового экрана
@main
struct MothDemoApp: App {
    /// Журнал с маскированием ключей и заголовков авторизации
    private let moth = Moth(configuration: Moth.Configuration(
        masking: Moth.Masking(
            keys: Constants.maskedKeys,
            headers: Moth.Masking.defaultHeaders
        )
    ))

    /// Сцена с корневым экраном
    var body: some Scene {
        WindowGroup {
            DemoRootView(moth: self.moth)
        }
    }
}

/// Стартовый экран с переключателем темы и кнопкой открытия журнала
struct DemoRootView: View {
    /// Журнал, который показывает демо
    let moth: Moth

    /// Показан ли журнал
    @State private var isLogPresented = false

    /// Включена ли тема с жёлтым акцентом
    @State private var isCustomTheme = false

    /// Тема журнала по состоянию переключателя
    private var theme: MothTheme {
        switch self.isCustomTheme {
        case true:
            return DemoTheme.yellow

        case false:
            return MothTheme.system
        }
    }

    /// Стартовый экран
    var body: some View {
        VStack(spacing: Constants.spacing) {
            Text(Constants.title)
                .font(Font.largeTitle.bold())

            Toggle(Constants.themeToggle, isOn: self.$isCustomTheme)
                .padding(.horizontal, Constants.spacing)

            Button(Constants.openButton) {
                self.isLogPresented = true
            }
            .buttonStyle(.borderedProminent)
        }
        .sheet(isPresented: self.$isLogPresented) {
            MothView(
                store: self.moth,
                theme: self.theme,
                onDismiss: { self.isLogPresented = false }
            )
        }
        .task {
            DemoSeed.seed(self.moth)
            await DemoSeed.runLive(self.moth)
        }
    }
}

// MARK: - Константы

private extension MothDemoApp {
    enum Constants {
        /// Ключи метаданных, query и JSON, значения которых маскируются
        static let maskedKeys: Set<String> = ["password", "phone", "token"]
    }
}

private extension DemoRootView {
    enum Constants {
        /// Отступ между элементами стартового экрана
        static let spacing: CGFloat = 16

        /// Заголовок стартового экрана
        static let title = String(localized: "Moth Demo")

        /// Подпись переключателя темы
        static let themeToggle = String(localized: "Yellow accent theme")

        /// Подпись кнопки открытия журнала
        static let openButton = String(localized: "Open logs")
    }
}
