#if os(iOS)
import MothCore
import SwiftUI

/// Модель выгрузки журнала в файл для «Поделиться»
@MainActor
final class ExportModel: ObservableObject {
    /// Ошибка выгрузки
    enum ExportError: Error {
        /// Под запрос нет ни одной записи
        case empty
    }

    /// Выгружается ли сейчас файл
    @Published private(set) var isPreparing = false

    /// Логгер, из которого выгружается журнал
    private let store: any LogStore

    /// Папка, куда пишется файл
    private let directory: URL

    /// Источник текущего времени для имени файла
    private let now: () -> Date

    /// Создаёт модель, файл пишется во временную папку, если не задана другая
    init(
        store: any LogStore,
        directory: URL = FileManager.default.temporaryDirectory,
        now: @escaping () -> Date = { return Date() }
    ) {
        self.store = store
        self.directory = directory
        self.now = now
    }

    /// Выгружает записи под запрос в файл и возвращает его адрес, nil в запросе – весь журнал
    func makeFile(format: LogExportFormat, query: LogQuery?) async throws -> URL {
        self.isPreparing = true
        defer { self.isPreparing = false }

        let query = query ?? LogQuery()

        guard try await self.store.count(matching: query) > .zero else {
            throw ExportError.empty
        }

        let data = try await self.store.export(format, matching: query)
        let url = self.directory.appendingPathComponent(self.fileName(for: format))

        try FileManager.default.createDirectory(
            at: self.directory,
            withIntermediateDirectories: true
        )
        try self.removeEarlierFiles()
        try data.write(to: url, options: Data.WritingOptions.atomic)

        return url
    }
}

// MARK: - Прежние файлы

private extension ExportModel {
    /// Удаляет выгрузки прежних запусков, чтобы они не копились в папке
    func removeEarlierFiles() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: self.directory.path)

        for name in names where name.hasPrefix(Constants.prefix) {
            try FileManager.default.removeItem(at: self.directory.appendingPathComponent(name))
        }
    }
}

// MARK: - Имя файла

private extension ExportModel {
    /// Имя файла по формату и текущему времени
    func fileName(for format: LogExportFormat) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Constants.locale)
        formatter.dateFormat = Constants.dateFormat

        switch format {
        case .html:
            return Constants.prefix + formatter.string(from: self.now()) + Constants.htmlExtension

        case .jsonl:
            return Constants.prefix + formatter.string(from: self.now()) + Constants.jsonlExtension
        }
    }
}

// MARK: - Константы

private extension ExportModel {
    enum Constants {
        /// Начало имени файла
        static let prefix = "moth-logs-"

        /// Расширение HTML-файла
        static let htmlExtension = ".html"

        /// Расширение JSONL-файла
        static let jsonlExtension = ".jsonl"

        /// Локаль форматтера, чтобы цифры не зависели от настроек
        static let locale = "en_US_POSIX"

        /// Формат даты в имени файла
        static let dateFormat = "yyyy-MM-dd-HHmmss"
    }
}
#endif
