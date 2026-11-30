import Foundation
import MothCore

/// Initial and live log entries for the demo
enum DemoSeed {
    /// Fills the log with entries of different categories and network requests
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

    /// Writes a new entry every few seconds until the task is cancelled
    static func runLive(_ moth: any LogWriter) async {
        var index = Int.zero
        while Task.isCancelled == false {
            try? await Task.sleep(nanoseconds: Constants.liveIntervalNanoseconds)
            index += Constants.liveStep
            Self.live(moth, index: index)
        }
    }
}

// MARK: - Entries

private extension DemoSeed {
    /// Writes one live entry, cycling through a request, a message and a warning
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

    /// Writes a request with no response that fails with a no-network error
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

    /// Writes a request with a response, an authorization header and bodies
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

    /// List response status: every ninth is 500, every seventh is 404
    static func status(index: Int) -> Int {
        if index % Constants.serverErrorEvery == Int.zero {
            return Constants.serverErrorStatus
        }

        if index % Constants.notFoundEvery == Int.zero {
            return Constants.notFoundStatus
        }

        return Constants.okStatus
    }

    /// List response body with a single item
    static func itemsBody(index: Int) -> String {
        let item = #"{"id":\#(index),"title":"Item \#(index)","tags":["a","b"]}"#

        return "\(Constants.itemsBodyHead)\(item)\(Constants.itemsBodyTail)"
    }
}

// MARK: - Constants

private extension DemoSeed {
    enum Constants {
        /// Address of the fake server
        static let baseURL = "https://api.example.com"

        /// Profile request address that fails without a network
        static let profileURL = URL(string: "https://api.example.com/api/v1/profile")
            ?? URL(fileURLWithPath: Constants.rootPath)

        /// GET method
        static let getMethod = "GET"

        /// Authorization header whose value is masked
        static let authorization = "Bearer eyJhbGciOiJIUzI1NiJ9.secret"

        /// Success response status
        static let okStatus = 200

        /// Server error status
        static let serverErrorStatus = 500

        /// Not found status
        static let notFoundStatus = 404

        /// Number of list requests
        static let listRequestCount = 30

        /// Every Nth list request fails with a server error
        static let serverErrorEvery = 9

        /// Every Nth list request fails with not found
        static let notFoundEvery = 7

        /// Number of list request duration steps
        static let durationSteps = 6

        /// List request duration step in seconds
        static let durationStep = 0.45

        /// Minimum list request duration in seconds
        static let durationBase = 0.08

        /// Slow sign-in duration in seconds
        static let slowDuration = 3.4

        /// Duration of the request with no response in seconds
        static let failedDuration = 0.02

        /// Polling duration in seconds
        static let pollDuration = 0.2

        /// Number of live entry kinds
        static let liveKinds = 3

        /// Live entry interval in nanoseconds
        static let liveIntervalNanoseconds: UInt64 = 3_000_000_000

        /// Live entry counter step
        static let liveStep = 1

        /// Index of the live entry kind that writes a message
        static let heartbeatCase = 1

        /// Root path used when the address cannot be parsed
        static let rootPath = "/"

        /// POST method
        static let postMethod = "POST"

        /// Authorization header name
        static let authorizationHeader = "Authorization"

        /// Content type header name
        static let contentTypeHeader = "Content-Type"

        /// JSON content type
        static let jsonType = "application/json"

        /// Response protocol version
        static let httpVersion = "HTTP/1.1"

        /// Payments category
        static let paymentsCategory = "payments"

        /// Start of the list request path
        static let itemsPath = "/api/v1/items?page="

        /// End of the list request with a secret token
        static let itemsQuery = "&token=abc123secret"

        /// Sign-in path
        static let loginPath = "/api/v1/login"

        /// Start of the polling path
        static let pollPath = "/api/v1/poll?tick="

        /// Sign-in request body with a password
        static let loginRequestBody = #"{"login":"user","password":"hunter2"}"#

        /// Sign-in response body with a token
        static let loginResponseBody = #"{"token":"eyJhbGciOiJIUzI1NiJ9.payload","expiresIn":3600}"#

        /// Start of the list response body
        static let itemsBodyHead = #"{"items":["#

        /// End of the list response body
        static let itemsBodyTail = #"],"total":30}"#

        /// App launch message
        static let launchMessage = "App did finish launching"

        /// Feature flags loading message
        static let flagsMessage = "Feature flags loaded"

        /// Feature flags loading payload
        static let flagsPayload = LogValue.object([
            "count": LogValue.int(42),
            "source": LogValue.string("remote"),
        ])

        /// Screen open message
        static let screenMessage = "Opened screen Home"

        /// Screen open payload
        static let screenPayload = LogValue.object([
            "screen": LogValue.string("Home"),
        ])

        /// Analytics event message
        static let eventMessage = "Event app_open"

        /// Analytics event payload
        static let eventPayload = LogValue.object([
            "user_type": LogValue.string("returning"),
        ])

        /// Unregistered push token message
        static let pushMessage = "Push token is not registered yet"

        /// Deep link open message
        static let deeplinkMessage = "Deeplink moth://loan/42"

        /// Payment form submission message
        static let paymentMessage = "Payment form submitted"

        /// Payment form payload with a phone number
        static let paymentPayload = LogValue.object([
            "phone": LogValue.string("+79991234567"),
            "amount": LogValue.int(15000),
        ])

        /// Card validation error message
        static let cardMessage = "Card validation failed"

        /// Card validation error payload
        static let cardPayload = LogValue.object([
            "reason": LogValue.string("expired"),
        ])

        /// Start of the heartbeat message
        static let heartbeatPrefix = "Heartbeat "

        /// Counter key in the heartbeat payload
        static let tickKey = "tick"

        /// Slow frame message
        static let slowFrameMessage = "Slow frame detected"

        /// Slow frame payload
        static let slowFramePayload = LogValue.object(["ms": LogValue.int(48)])
    }
}
