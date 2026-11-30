import Foundation

// MARK: - Export

extension Moth {
    /// Exports entries matching the query from oldest to newest
    public func export(
        _ format: LogExportFormat,
        matching query: LogQuery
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

// MARK: - Pages

private extension Moth {
    /// HTML page, launch entries outside the selection are read after all pages
    func exportedHTML(matching query: LogQuery) async throws -> Data {
        var builder = try HTMLExporter.Builder(
            slowThreshold: self.slowRequestThreshold,
            timeZone: self.timeZone
        )

        try await self.forEachExportedPage(matching: query) { entries in
            builder.append(entries)
        }

        guard builder.entryCount > .zero else {
            return Data()
        }

        let launchEntries = try await self.launchEntries()

        return try builder.finish(launchEntries: self.exportedVersion(of: launchEntries))
    }

    /// Reads matching entries in pages by cursor from oldest to newest and passes them masked
    func forEachExportedPage(
        matching query: LogQuery,
        _ body: ([LogEntry]) -> Void
    ) async throws {
        // A cursor instead of an offset so cleanup during export does not shift pages
        var cursor: LogCursor?
        var pageQuery = query
        pageQuery.order = .oldestFirst

        repeat {
            let page = try await self.storage.page(
                matching: pageQuery,
                after: cursor,
                limit: Constants.exportPageSize
            )

            body(self.exportedVersion(of: page.entries))
            cursor = page.next
        } while cursor != nil
    }
}

// MARK: - Launch entries

extension Moth {
    /// Launch entries of all launches from oldest to newest
    func launchEntries() async throws -> [LogEntry] {
        // Text search narrows the query in the database, otherwise the whole category is parsed
        var query = LogQuery(categories: [.lifecycle], text: LaunchInfo.message)
        query.order = .oldestFirst
        query.limit = nil

        return try await self.storage.entries(matching: query).filter { entry in
            return LaunchInfo.isLaunchEntry(entry)
        }
    }
}

// MARK: - Masking

private extension Moth {
    /// Entries for export, always masked since older ones may be stored unmasked
    func exportedVersion(of entries: [LogEntry]) -> [LogEntry] {
        guard let masking = self.masking else {
            return entries
        }

        let masker = LogMasker(masking: masking)

        return entries.map { entry in return masker.mask(entry) }
    }
}

// MARK: - Constants

private extension Moth {
    enum Constants {
        /// Number of entries read per export page
        static let exportPageSize = 1_000
    }
}
