#if os(iOS)
import MothCore
import SwiftUI

/// Presents the journal viewer in SwiftUI
public struct MothView: View {
    /// Замыкание закрытия, nil – кнопки закрытия нет
    let onDismiss: (() -> Void)?

    /// Тема оформления
    private let theme: MothTheme

    /// Модель ленты, живёт столько же, сколько вью
    @StateObject private var model: FeedModel

    /// Creates the journal viewer for the given logger, with a close button that calls onDismiss
    public init(moth: Moth, theme: MothTheme = MothTheme.system, onDismiss: (() -> Void)? = nil) {
        self.init(store: moth, theme: theme, onDismiss: onDismiss)
    }

    /// Создаёт просмотрщик по внутреннему контракту журнала, шов для тестов и превью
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
            // Подписка живёт, пока открыт журнал, переходы к записи и настройкам её не снимают
            .task {
                await self.model.start()
            }
            .onDisappear {
                self.model.stop()
            }
    }
}

// MARK: - Навигация

private extension MothView {
    /// Стек переходов: NavigationStack на iOS 16 и новее, на iOS 15 – NavigationView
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

    /// Лента журнала, корень стека переходов
    var feed: some View {
        return FeedScreen(model: self.model, onDone: self.onDismiss)
            // Навбар просмотрщика не берёт оформление у UIAppearance приложения
            .background(NavigationBarReset())
    }
}

// MARK: - Превью

#if DEBUG
struct MothView_Previews: PreviewProvider {
    /// Логгер в памяти с обычными и сетевыми записями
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

// MARK: - Помощники

private extension MothView_Previews {
    /// Пишет GET-запрос с кодом ответа, nil – запрос без ответа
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

// MARK: - Константы

private extension MothView_Previews {
    enum Constants {
        /// Лимит хранилища превью
        static let storageLimit = 1_000

        /// Адрес сервера запросов превью
        static let host = "https://api.example.com"

        /// Успешный код ответа
        static let okStatus = 200

        /// Код ответа «не найдено»
        static let notFoundStatus = 404

        /// Длительность быстрого запроса в секундах
        static let fastDuration: TimeInterval = 0.08

        /// Длительность медленного запроса в секундах, выше порога
        static let slowDuration: TimeInterval = 1.88

        /// Длительность очень медленного запроса в секундах, выше трёх порогов
        static let verySlowDuration: TimeInterval = 3.4

        /// Длительность запроса без ответа в секундах
        static let timeoutDuration: TimeInterval = 0.02

        /// Путь входа
        static let loginPath = "/api/v1/login"

        /// Путь профиля
        static let profilePath = "/api/v1/profile"

        /// Путь первой страницы списка
        static let itemsPath = "/api/v1/items?page=1"

        /// Путь далёкой страницы списка
        static let pagePath = "/api/v1/items?page=14"

        /// Сообщение аналитики
        static let eventMessage = "Event app_open"

        /// Сообщение навигации
        static let screenMessage = "Opened screen Home"

        /// Сообщение предупреждения
        static let pushMessage = "Push token is not registered yet"

        /// Сообщение ошибки
        static let cardMessage = "Card validation failed"
    }
}
#endif
#endif
