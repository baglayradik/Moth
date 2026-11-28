import Foundation

// MARK: - Экспорт

extension Moth {
    /// Выгружает записи под запрос от старых к новым, читая их страницами
    public func export(
        _ format: LogExportFormat,
        matching query: LogQuery = LogQuery()
    ) async throws -> Data {
        await self.pipeline.waitForQueue()

        switch format {
        case .html:
            return try await self.exportedHTML(matching: query)

        case .jsonl:
            var data = Data()

            try await self.forEachExportedPage(matching: query) { entries in
                data.append(JSONLExporter.export(entries))
            }

            return data
        }
    }
}

// MARK: - Страницы

private extension Moth {
    /// Страница HTML, записи о запуске вне выборки дочитываются после всех страниц
    func exportedHTML(matching query: LogQuery) async throws -> Data {
        var builder = try HTMLExporter.Builder()

        try await self.forEachExportedPage(matching: query) { entries in
            builder.append(entries)
        }

        guard builder.entryCount > .zero else {
            return Data()
        }

        let launchEntries = try await self.launchEntries(of: builder.launchIDsWithoutLaunchEntry)

        return try builder.finish(launchEntries: self.exportedVersion(of: launchEntries))
    }

    /// Читает записи под запрос страницами по курсору от старых к новым и отдаёт их скрытыми
    func forEachExportedPage(
        matching query: LogQuery,
        _ body: ([LogEntry]) -> Void
    ) async throws {
        // Курсор вместо сдвига: чистка старых записей во время выгрузки не сдвигает страницы
        var cursor: LogCursor?

        repeat {
            let page = try await self.storage.page(
                matching: query,
                after: cursor,
                limit: Constants.exportPageSize
            )

            body(self.exportedVersion(of: page.entries))
            cursor = page.next
        } while cursor != nil
    }
}

// MARK: - Записи о запуске

private extension Moth {
    /// Записи о запуске указанных запусков, нужны для сведений о запуске на странице
    func launchEntries(of launchIDs: Set<UUID>) async throws -> [LogEntry] {
        guard launchIDs.isEmpty == false else {
            return []
        }

        var query = LogQuery(categories: [.lifecycle])
        query.order = .oldestFirst
        query.limit = nil

        return try await self.storage.entries(matching: query).filter { entry in
            return LaunchInfo.isLaunchEntry(entry) && launchIDs.contains(entry.launchID)
        }
    }
}

// MARK: - Маскирование

private extension Moth {
    /// Записи для выгрузки, они скрываются всегда, раньше они могли храниться без маскирования
    func exportedVersion(of entries: [LogEntry]) -> [LogEntry] {
        guard let masking = self.masking else {
            return entries
        }

        let masker = LogMasker(masking: masking)

        return entries.map { entry in return masker.mask(entry) }
    }
}

// MARK: - Константы

private extension Moth {
    enum Constants {
        /// Сколько записей читается за одну страницу выгрузки
        static let exportPageSize = 1_000
    }
}
