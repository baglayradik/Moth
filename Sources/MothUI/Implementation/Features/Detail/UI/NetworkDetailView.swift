#if os(iOS)
import MothCore
import SwiftUI

/// Network part of the entry card
struct NetworkDetailView: View {
    /// Theme from the environment
    @Environment(\.mothTheme) private var theme

    /// Selected tab
    @State private var tab = Tab.request

    /// Network entry
    private let record: NetworkRecord

    /// Request body as JSON, nil for an empty or plain-text body
    private let requestJSON: LogValue?

    /// Response body as JSON, nil for an empty or plain-text body
    private let responseJSON: LogValue?

    /// Creates the view from a network entry, parsing the bodies once
    init(record: NetworkRecord) {
        self.record = record
        self.requestJSON = NetworkDetailView.json(record.request.body)
        self.responseJSON = NetworkDetailView.json(record.response?.body)
    }

    /// View content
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

// MARK: - Tabs

extension NetworkDetailView {
    /// Screen tab
    enum Tab: CaseIterable {
        /// Request
        case request

        /// Response or error
        case response

        /// cURL command
        case curl

        /// Tab title key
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

// MARK: - Tab content

private extension NetworkDetailView {
    /// Response headers and body, or the error description without a response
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

    /// Exchange error text, or the status name without an error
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

    /// Headers card with "name – value" rows sorted by name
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

    /// "Body · size" card: a tree for JSON, a code block for anything else
    func bodyCard(_ body: String?, json: LogValue?) -> some View {
        let title = Strings.text(Constants.bodyKey)
        let sized = body.map { body in
            return DetailText.joined(title, DetailText.size(body.utf8.count))
        } ?? title

        // The whole JSON, formatted, so it can be forwarded to someone else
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

    /// Card with the monospaced error text
    func textCard(title key: String, text: String) -> some View {
        return SectionCard(title: Strings.text(key)) {
            MaskedText(text)
                .font(self.theme.fonts.monospacedCaption)
                .foregroundColor(self.theme.colors.primaryText)
                .textSelection(EnabledTextSelectability.enabled)
        }
    }

    /// Gray empty state text
    func placeholder(_ key: String) -> some View {
        return Text(verbatim: Strings.text(key))
            .font(self.theme.fonts.subheadline)
            .foregroundColor(self.theme.colors.secondaryText)
    }

    /// Parses the body as JSON, nil for plain text
    static func json(_ body: String?) -> LogValue? {
        guard let body = body else {
            return nil
        }

        return try? JSONDecoder().decode(LogValue.self, from: Data(body.utf8))
    }
}

// MARK: - Constants

private extension NetworkDetailView {
    enum Constants {
        /// Request tab title key
        static let requestTabKey = "entry.request"

        /// Response tab title key
        static let responseTabKey = "entry.response"

        /// cURL tab title key
        static let curlTabKey = "entry.curl"

        /// Exchange error format: domain, code and description
        static let failureFormat = "%@ %d: %@"

        /// Headers card title key
        static let headersKey = "entry.headers"

        /// Body card title key
        static let bodyKey = "entry.body"

        /// Error card title key
        static let failureKey = "entry.failure"

        /// Parse error card title key
        static let decodingErrorKey = "entry.decodingError"

        /// Empty body key
        static let noBodyKey = "entry.noBody"

        /// Empty headers key
        static let noHeadersKey = "entry.noHeaders"

        /// Spacing between blocks
        static let spacing: CGFloat = 12

        /// Extra space under the segment, 14 together with the spacing as in the design
        static let segmentBottomPadding: CGFloat = 2
    }
}
#endif
