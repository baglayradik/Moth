#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Navigation bar

extension FeedScreen {
    /// Close button, shown only when the closure is set
    @ViewBuilder var closeButton: some View {
        if let onDone = self.onDone {
            Button(action: onDone) {
                Image(systemName: Constants.closeIcon)
            }
            .accessibilityLabel(Text(verbatim: Strings.text(Constants.closeKey)))
        }
    }

    /// "Share" menu with HTML and JSONL, filtered and full log
    @ViewBuilder var shareMenu: some View {
        if self.exportModel.isPreparing {
            ProgressView()
                .accessibilityLabel(Text(verbatim: Strings.text(Constants.preparingKey)))
        } else {
            Menu {
                self.shareButton(Constants.htmlFilteredKey, LogExportFormat.html, filtered: true)
                self.shareButton(Constants.htmlAllKey, LogExportFormat.html, filtered: false)
                self.shareButton(Constants.jsonlFilteredKey, LogExportFormat.jsonl, filtered: true)
                self.shareButton(Constants.jsonlAllKey, LogExportFormat.jsonl, filtered: false)
            } label: {
                Image(systemName: Constants.shareIcon)
                    .accessibilityLabel(Text(verbatim: Strings.text(Constants.shareKey)))
            }
        }
    }

    /// Menu item that exports in the given format
    func shareButton(_ key: String, _ format: LogExportFormat, filtered: Bool) -> some View {
        return Button(Strings.text(key)) {
            self.share(format, query: filtered ? self.model.query : nil)
        }
    }

    /// Exports a file and shows the share sheet, empty results and errors as an alert
    func share(_ format: LogExportFormat, query: LogQuery?) {
        Task {
            do {
                self.sharedURL = try await self.exportModel.makeFile(format: format, query: query)
                self.isSharePresented = true
            } catch ExportModel.ExportError.empty {
                self.shareAlertMessage = nil
                self.shareAlertTitle = Strings.text(Constants.shareEmptyKey)
            } catch {
                self.shareAlertMessage = error.localizedDescription
                self.shareAlertTitle = Strings.text(Constants.shareErrorKey)
            }
        }
    }

    /// Export alert presentation binding, dismissing it clears the text
    var isShareAlertPresented: Binding<Bool> {
        return Binding(
            get: { return self.shareAlertTitle != nil },
            set: { isPresented in
                if isPresented == false {
                    self.shareAlertTitle = nil
                }
            }
        )
    }
}

// MARK: - Constants

private extension FeedScreen {
    enum Constants {
        /// Close button accessibility label key
        static let closeKey = "feed.close"

        /// "Share" button accessibility label key
        static let shareKey = "feed.share"

        /// Filtered HTML item key
        static let htmlFilteredKey = "feed.share.htmlFiltered"

        /// Full log HTML item key
        static let htmlAllKey = "feed.share.htmlAll"

        /// Filtered JSONL item key
        static let jsonlFilteredKey = "feed.share.jsonlFiltered"

        /// Full log JSONL item key
        static let jsonlAllKey = "feed.share.jsonlAll"

        /// File preparation accessibility label key
        static let preparingKey = "feed.share.preparing"

        /// Export error alert title key
        static let shareErrorKey = "feed.share.error"

        /// Empty results alert title key
        static let shareEmptyKey = "feed.share.empty"

        /// Close icon
        static let closeIcon = "xmark"

        /// "Share" icon
        static let shareIcon = "square.and.arrow.up"
    }
}
#endif
