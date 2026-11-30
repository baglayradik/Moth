import Foundation
import MothCore

/// Начальные и «живые» записи журнала для демо
enum DemoSeed {
    /// Заполняет журнал записями разных категорий и сетевыми запросами
    static func seed(_ moth: any LogWriter) {
        moth.info(Constants.launchMessage, category: .lifecycle)
        moth.debug(Constants.flagsMessage, payload: Constants.flagsPayload)
        moth.info(
            Constants.screenMessage,
            category: .navigation,
            payload: Constants.screenPayload
        )
        moth.info(
            Constants.eventMessage,
            category: .analytics,
            payload: Constants.eventPayload
        )
        moth.warning(Constants.pushMessage, category: .push)
        moth.info(Constants.deeplinkMessage, category: .deeplink)
        moth.info(
            Constants.paymentMessage,
            category: LogCategory(rawValue: Constants.paymentsCategory),
            payload: Constants.paymentPayload
        )
        moth.error(
            Constants.cardMessage,
            category: LogCategory(rawValue: Constants.paymentsCategory),
            payload: Constants.cardPayload
        )

        for index in Int.zero..<Constants.listRequestCount {
            Self.request(
                moth,
                path: "\(Constants.itemsPath)\(index)\(Constants.itemsQuery)",
                status: Self.status(index: index),
                duration: Double(index % Constants.durationSteps) * Constants.durationStep
                    + Constants.durationBase,
                body: Self.itemsBody(index: index)
            )
        }

        Self.request(
            moth,
            path: Constants.loginPath,
            method: Constants.postMethod,
            status: Constants.okStatus,
            duration: Constants.slowDuration,
            requestBody: Constants.loginRequestBody,
            body: Constants.loginResponseBody
        )

        Self.failedRequest(moth)
    }

    /// Раз в несколько секунд пишет новую запись, пока задача не отменена
    static func runLive(_ moth: any LogWriter) async {
        var index = Int.zero
        while Task.isCancelled == false {
            try? await Task.sleep(nanoseconds: Constants.liveIntervalNanoseconds)
            index += Constants.liveStep
            Self.live(moth, index: index)
        }
    }
}

// MARK: - Записи

private extension DemoSeed {
    /// Пишет одну «живую» запись: запрос, сообщение или предупреждение по кругу
    static func live(_ moth: any LogWriter, index: Int) {
        switch index % Constants.liveKinds {
        case Int.zero:
            Self.request(
                moth,
                path: "\(Constants.pollPath)\(index)",
                status: Constants.okStatus,
                duration: Constants.pollDuration,
                body: #"{"ok":true,"tick":\#(index)}"#
            )

        case Constants.heartbeatCase:
            moth.info(
                "\(Constants.heartbeatPrefix)\(index)",
                payload: LogValue.object([
                    Constants.tickKey: LogValue.int(Int64(index)),
                ])
            )

        default:
            moth.warning(
                Constants.slowFrameMessage,
                category: .lifecycle,
                payload: Constants.slowFramePayload
            )
        }
    }

    /// Пишет запрос без ответа с ошибкой отсутствия сети
    static func failedRequest(_ moth: any LogWriter) {
        var request = URLRequest(url: Constants.profileURL)
        request.httpMethod = Constants.getMethod
        moth.network(
            request: request,
            response: nil,
            body: nil,
            error: URLError(.notConnectedToInternet),
            duration: Constants.failedDuration
        )
    }

    /// Пишет запрос с ответом, заголовком авторизации и телами
    static func request(
        _ moth: any LogWriter,
        path: String,
        method: String = Constants.getMethod,
        status: Int,
        duration: TimeInterval,
        requestBody: String? = nil,
        body: String
    ) {
        let url = URL(string: Constants.baseURL + path) ?? Constants.profileURL
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(Constants.authorization, forHTTPHeaderField: Constants.authorizationHeader)
        request.setValue(Constants.jsonType, forHTTPHeaderField: Constants.contentTypeHeader)
        request.httpBody = requestBody?.data(using: String.Encoding.utf8)
        let response = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: Constants.httpVersion,
            headerFields: [Constants.contentTypeHeader: Constants.jsonType]
        )
        moth.network(
            request: request,
            response: response,
            body: body.data(using: String.Encoding.utf8),
            duration: duration
        )
    }

    /// Статус ответа списка: каждый девятый 500, каждый седьмой 404
    static func status(index: Int) -> Int {
        if index % Constants.serverErrorEvery == Int.zero {
            return Constants.serverErrorStatus
        }

        if index % Constants.notFoundEvery == Int.zero {
            return Constants.notFoundStatus
        }

        return Constants.okStatus
    }

    /// Тело ответа списка с одним элементом
    static func itemsBody(index: Int) -> String {
        let item = #"{"id":\#(index),"title":"Item \#(index)","tags":["a","b"]}"#

        return "\(Constants.itemsBodyHead)\(item)\(Constants.itemsBodyTail)"
    }
}

// MARK: - Константы

private extension DemoSeed {
    enum Constants {
        /// Адрес выдуманного сервера
        static let baseURL = "https://api.example.com"

        /// Адрес запроса профиля, который падает без сети
        static let profileURL = URL(string: "https://api.example.com/api/v1/profile")
            ?? URL(fileURLWithPath: Constants.rootPath)

        /// Метод GET
        static let getMethod = "GET"

        /// Заголовок авторизации, значение которого маскируется
        static let authorization = "Bearer eyJhbGciOiJIUzI1NiJ9.secret"

        /// Статус успешного ответа
        static let okStatus = 200

        /// Статус ошибки сервера
        static let serverErrorStatus = 500

        /// Статус «не найдено»
        static let notFoundStatus = 404

        /// Количество запросов списка
        static let listRequestCount = 30

        /// Каждый какой по счёту запрос завершается ошибкой сервера
        static let serverErrorEvery = 9

        /// Каждый какой по счёту запрос завершается кодом «не найдено»
        static let notFoundEvery = 7

        /// Количество ступеней длительности запросов списка
        static let durationSteps = 6

        /// Шаг длительности запросов списка в секундах
        static let durationStep = 0.45

        /// Минимальная длительность запроса списка в секундах
        static let durationBase = 0.08

        /// Длительность медленного входа в секундах
        static let slowDuration = 3.4

        /// Длительность запроса без ответа в секундах
        static let failedDuration = 0.02

        /// Длительность опроса в секундах
        static let pollDuration = 0.2

        /// Количество видов «живых» записей
        static let liveKinds = 3

        /// Интервал «живых» записей в наносекундах
        static let liveIntervalNanoseconds: UInt64 = 3_000_000_000

        /// Шаг счётчика «живых» записей
        static let liveStep = 1

        /// Номер вида «живой» записи с сообщением
        static let heartbeatCase = 1

        /// Корневой путь на случай неразобранного адреса
        static let rootPath = "/"

        /// Метод POST
        static let postMethod = "POST"

        /// Имя заголовка авторизации
        static let authorizationHeader = "Authorization"

        /// Имя заголовка типа содержимого
        static let contentTypeHeader = "Content-Type"

        /// Тип содержимого JSON
        static let jsonType = "application/json"

        /// Версия протокола ответов
        static let httpVersion = "HTTP/1.1"

        /// Категория платежей
        static let paymentsCategory = "payments"

        /// Начало пути запроса списка
        static let itemsPath = "/api/v1/items?page="

        /// Конец запроса списка с секретным токеном
        static let itemsQuery = "&token=abc123secret"

        /// Путь входа
        static let loginPath = "/api/v1/login"

        /// Начало пути опроса
        static let pollPath = "/api/v1/poll?tick="

        /// Тело запроса входа с паролем
        static let loginRequestBody = #"{"login":"user","password":"hunter2"}"#

        /// Тело ответа входа с токеном
        static let loginResponseBody = #"{"token":"eyJhbGciOiJIUzI1NiJ9.payload","expiresIn":3600}"#

        /// Начало тела ответа списка
        static let itemsBodyHead = #"{"items":["#

        /// Конец тела ответа списка
        static let itemsBodyTail = #"],"total":30}"#

        /// Сообщение о запуске приложения
        static let launchMessage = "App did finish launching"

        /// Сообщение о загрузке флагов
        static let flagsMessage = "Feature flags loaded"

        /// Данные загрузки флагов
        static let flagsPayload = LogValue.object([
            "count": LogValue.int(42),
            "source": LogValue.string("remote"),
        ])

        /// Сообщение об открытии экрана
        static let screenMessage = "Opened screen Home"

        /// Данные открытия экрана
        static let screenPayload = LogValue.object([
            "screen": LogValue.string("Home"),
        ])

        /// Сообщение события аналитики
        static let eventMessage = "Event app_open"

        /// Данные события аналитики
        static let eventPayload = LogValue.object([
            "user_type": LogValue.string("returning"),
        ])

        /// Сообщение о незарегистрированном пуш-токене
        static let pushMessage = "Push token is not registered yet"

        /// Сообщение об открытии диплинка
        static let deeplinkMessage = "Deeplink moth://loan/42"

        /// Сообщение об отправке формы платежа
        static let paymentMessage = "Payment form submitted"

        /// Данные формы платежа с телефоном
        static let paymentPayload = LogValue.object([
            "phone": LogValue.string("+79991234567"),
            "amount": LogValue.int(15000),
        ])

        /// Сообщение об ошибке проверки карты
        static let cardMessage = "Card validation failed"

        /// Данные ошибки проверки карты
        static let cardPayload = LogValue.object([
            "reason": LogValue.string("expired"),
        ])

        /// Начало сообщения о пульсе
        static let heartbeatPrefix = "Heartbeat "

        /// Ключ счётчика в данных пульса
        static let tickKey = "tick"

        /// Сообщение о медленном кадре
        static let slowFrameMessage = "Slow frame detected"

        /// Данные медленного кадра
        static let slowFramePayload = LogValue.object(["ms": LogValue.int(48)])
    }
}
