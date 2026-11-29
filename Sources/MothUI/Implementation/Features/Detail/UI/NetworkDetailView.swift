#if os(iOS)
import MothCore
import SwiftUI

/// Сетевая часть карточки записи
struct NetworkDetailView: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Выбранная вкладка
    @State private var tab = Tab.request

    /// Сетевая запись
    private let record: NetworkRecord

    /// Тело запроса как JSON, nil у пустого и обычного текста
    private let requestJSON: JSONValue?

    /// Тело ответа как JSON, nil у пустого и обычного текста
    private let responseJSON: JSONValue?

    /// Создаёт вид по сетевой записи, тела разбираются один раз
    init(record: NetworkRecord) {
        self.record = record
        self.requestJSON = NetworkDetailView.json(record.request.body)
        self.responseJSON = NetworkDetailView.json(record.response?.body)
    }

    /// Содержимое вида
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
            GlassSegment(items: Tab.allCases, selection: self.$tab) { tab in
                return Strings.text(tab.titleKey)
            }
            .padding(.bottom, Constants.segmentBottomPadding)

            switch self.tab {
            case .request:
                self.headersCard(self.record.request.headers)
                self.bodyCard(self.record.request.body, json: self.requestJSON)

            case .response:
                self.responseContent

            case .curl:
                SectionCard(
                    title: Strings.text(Constants.curlTabKey),
                    copyText: { return self.record.cURL }
                ) {
                    CodeBlock(self.record.cURL)
                }
            }
        }
    }
}

// MARK: - Вкладки

extension NetworkDetailView {
    /// Вкладка экрана
    enum Tab: CaseIterable {
        /// Запрос
        case request

        /// Ответ или ошибка
        case response

        /// cURL-команда
        case curl

        /// Ключ названия вкладки
        var titleKey: String {
            switch self {
            case .request:
                return Constants.requestTabKey

            case .response:
                return Constants.responseTabKey

            case .curl:
                return Constants.curlTabKey
            }
        }
    }
}

// MARK: - Содержимое вкладок

private extension NetworkDetailView {
    /// Заголовки и тело ответа, а без ответа – описание ошибки
    @ViewBuilder var responseContent: some View {
        if let response = self.record.response {
            self.headersCard(response.headers)
            self.bodyCard(response.body, json: self.responseJSON)

            if let error = response.decodingError {
                self.textCard(title: Constants.decodingErrorKey, text: error)
            }
        } else {
            self.textCard(title: Constants.failureKey, text: self.failureText)
        }
    }

    /// Текст ошибки обмена, а без неё название статуса
    var failureText: String {
        guard let failure = self.record.failure else {
            return StatusFormatter(status: self.record.status).title
        }

        return String(
            format: Constants.failureFormat,
            failure.domain,
            failure.code,
            failure.message
        )
    }

    /// Карточка заголовков «имя – значение» в порядке имён
    func headersCard(_ headers: [String: String]) -> some View {
        let sorted = headers.sorted { lhs, rhs in return lhs.key < rhs.key }

        return SectionCard(title: Strings.text(Constants.headersKey)) {
            if sorted.isEmpty {
                self.placeholder(Constants.noHeadersKey)
            } else {
                SectionRows(items: sorted) { header in
                    KeyValueRow(key: header.key, value: header.value)
                }
            }
        }
    }

    /// Карточка «Тело · размер»: дерево для JSON, блок кода для остального
    func bodyCard(_ body: String?, json: JSONValue?) -> some View {
        let title = Strings.text(Constants.bodyKey)
        let sized = body.map { body in
            return DetailText.joined(title, DetailText.size(body.utf8.count))
        } ?? title

        // Весь JSON целиком, отформатированный, чтобы переслать его другому
        let copyText: (() -> String)? = json.map { value in
            return { return JSONView.text(of: value) }
        } ?? body.map { body in
            return { return body }
        }

        return SectionCard(title: sized, copyText: copyText) {
            if let value = json {
                JSONView(value: value)
            } else if let body = body {
                CodeBlock(body)
            } else {
                self.placeholder(Constants.noBodyKey)
            }
        }
    }

    /// Карточка с моноширинным текстом ошибки
    func textCard(title key: String, text: String) -> some View {
        return SectionCard(title: Strings.text(key)) {
            MaskedText(text)
                .font(self.theme.fonts.monospacedCaption)
                .foregroundColor(self.theme.colors.primaryText)
                .textSelection(EnabledTextSelectability.enabled)
        }
    }

    /// Серый текст пустого состояния
    func placeholder(_ key: String) -> some View {
        return Text(verbatim: Strings.text(key))
            .font(self.theme.fonts.subheadline)
            .foregroundColor(self.theme.colors.secondaryText)
    }

    /// Разбирает тело как JSON, у обычного текста результат nil
    static func json(_ body: String?) -> JSONValue? {
        guard let body = body else {
            return nil
        }

        return try? JSONDecoder().decode(JSONValue.self, from: Data(body.utf8))
    }
}

// MARK: - Константы

private extension NetworkDetailView {
    enum Constants {
        /// Ключ названия вкладки запроса
        static let requestTabKey = "entry.request"

        /// Ключ названия вкладки ответа
        static let responseTabKey = "entry.response"

        /// Ключ названия вкладки cURL
        static let curlTabKey = "entry.curl"

        /// Формат ошибки обмена: домен, код и описание
        static let failureFormat = "%@ %d: %@"

        /// Ключ заголовка карточки заголовков
        static let headersKey = "entry.headers"

        /// Ключ заголовка карточки тела
        static let bodyKey = "entry.body"

        /// Ключ заголовка карточки ошибки
        static let failureKey = "entry.failure"

        /// Ключ заголовка карточки ошибки разбора
        static let decodingErrorKey = "entry.decodingError"

        /// Ключ пустого тела
        static let noBodyKey = "entry.noBody"

        /// Ключ пустых заголовков
        static let noHeadersKey = "entry.noHeaders"

        /// Расстояние между блоками
        static let spacing: CGFloat = 12

        /// Добавка под сегментом, вместе с расстоянием 14 как в макете
        static let segmentBottomPadding: CGFloat = 2
    }
}
#endif
