#if os(iOS)
import MothCore
import SwiftUI

// MARK: - Навбар

extension FeedScreen {
    /// Кнопка закрытия, видна только при заданном замыкании
    @ViewBuilder var closeButton: some View {
        if let onDone = self.onDone {
            Button(action: onDone) {
                Image(systemName: Constants.closeIcon)
            }
            .accessibilityLabel(Text(verbatim: Strings.text(Constants.closeKey)))
        }
    }

    /// Меню «Поделиться»: HTML и JSONL, с текущими фильтрами и весь журнал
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

    /// Пункт меню выгрузки в заданном формате
    func shareButton(_ key: String, _ format: LogExportFormat, filtered: Bool) -> some View {
        return Button(Strings.text(key)) {
            self.share(format, query: filtered ? self.model.query : nil)
        }
    }

    /// Выгружает файл и показывает системный лист, пустую выборку и ошибку – алертом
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

    /// Привязка показа алерта выгрузки, закрытие сбрасывает текст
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

// MARK: - Константы

private extension FeedScreen {
    enum Constants {
        /// Ключ озвучки кнопки закрытия
        static let closeKey = "feed.close"

        /// Ключ озвучки кнопки «Поделиться»
        static let shareKey = "feed.share"

        /// Ключ пункта HTML с фильтрами
        static let htmlFilteredKey = "feed.share.htmlFiltered"

        /// Ключ пункта HTML со всем журналом
        static let htmlAllKey = "feed.share.htmlAll"

        /// Ключ пункта JSONL с фильтрами
        static let jsonlFilteredKey = "feed.share.jsonlFiltered"

        /// Ключ пункта JSONL со всем журналом
        static let jsonlAllKey = "feed.share.jsonlAll"

        /// Ключ озвучки подготовки файла
        static let preparingKey = "feed.share.preparing"

        /// Ключ заголовка алерта ошибки выгрузки
        static let shareErrorKey = "feed.share.error"

        /// Ключ заголовка алерта пустой выборки
        static let shareEmptyKey = "feed.share.empty"

        /// Значок закрытия
        static let closeIcon = "xmark"

        /// Значок «Поделиться»
        static let shareIcon = "square.and.arrow.up"
    }
}
#endif
