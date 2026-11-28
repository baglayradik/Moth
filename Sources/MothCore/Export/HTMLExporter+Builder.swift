import Foundation

extension HTMLExporter {
    /// Собирает страницу по ходу чтения: записи сразу дописываются в данные страницы
    struct Builder {
        /// Язык страницы без JavaScript
        let language: String

        /// Часовой пояс времени записей на странице
        let timeZone: TimeZone

        /// Число записей на странице
        private(set) var entryCount = Int.zero

        /// Число записей по уровням
        private(set) var levelCounts: [LogLevel: Int] = [:]

        /// Запуски в порядке первой записи
        private(set) var launches: [Launch] = []

        /// Дата первой записи
        private(set) var firstDate: Date?

        /// Дата последней записи
        private(set) var lastDate: Date?

        /// Шаблон страницы
        private let template: Template

        /// Готовая часть страницы
        private var data: Data

        /// Номер запуска в launches по идентификатору
        private var launchIndexes: [UUID: Int] = [:]

        /// Кодировщик записей в формате JSONL
        private let encoder = JSONEncoder.moth()

        /// Читает шаблон и начинает страницу до списка записей
        /// - parameter slowThreshold: Порог медленного запроса в секундах
        /// - parameter timeZone: Часовой пояс времени записей
        init(slowThreshold: TimeInterval, timeZone: TimeZone) throws {
            let language = HTMLExporter.Text.language
            let template = try Template(language: language, title: HTMLExporter.Text.title)
            let timeZoneIdentifier = try JSONEncoder.moth().encode(timeZone.identifier)
            let threshold = try JSONEncoder.moth().encode(slowThreshold)

            self.language = language
            self.timeZone = timeZone
            self.template = template
            self.data = Data(template.head.utf8)
            self.data.append(Data(Constants.dataStart.utf8))
            self.data.append(HTMLExporter.scriptSafeJSON(threshold))
            self.data.append(Data(Constants.timeZoneStart.utf8))
            self.data.append(HTMLExporter.scriptSafeJSON(timeZoneIdentifier))
            self.data.append(Data(Constants.entriesStart.utf8))
        }

        /// Добавляет записи, следующие от старых к новым за уже добавленными
        mutating func append(_ entries: [LogEntry]) {
            entries.forEach { entry in self.appendEntry(entry) }
        }

        /// Запуски, о которых в выборке нет записи о запуске
        var launchIDsWithoutLaunchEntry: Set<UUID> {
            let ids = self.launches
                .filter { launch in return launch.metadata == nil }
                .map { launch in return launch.id }

            return Set(ids)
        }

        /// Завершает страницу: запуски, сводка без JavaScript и конец шаблона
        /// - parameter launchEntries: Записи о запуске вне выборки со сведениями о запуске
        mutating func finish(launchEntries: [LogEntry]) throws -> Data {
            launchEntries.forEach { entry in self.applyLaunchEntry(entry) }

            let launches = try self.encoder.encode(self.launches)

            self.data.append(Data(Constants.launchesStart.utf8))
            self.data.append(HTMLExporter.scriptSafeJSON(launches))
            self.data.append(Data(Constants.dataEnd.utf8))
            self.data.append(Data(self.template.middle.utf8))
            self.data.append(Data(HTMLExporter.summaryHTML(of: self).utf8))
            self.data.append(Data(self.template.tail.utf8))

            return self.data
        }
    }

    /// Запуск приложения в данных страницы
    struct Launch: Encodable {
        /// Идентификатор запуска
        let id: UUID

        /// Дата записи о запуске, без неё – дата первой записи запуска
        var date: Date

        /// Метаданные записи о запуске, nil – записи о запуске нет
        var metadata: [String: String]?
    }
}

// MARK: - Запись

private extension HTMLExporter.Builder {
    /// Дописывает запись в данные и учитывает её в итогах, запись без JSON пропускается
    mutating func appendEntry(_ entry: LogEntry) {
        guard let json = try? self.encoder.encode(entry) else {
            return
        }

        if self.entryCount > .zero {
            self.data.append(Data(Constants.separator.utf8))
        }

        self.data.append(HTMLExporter.scriptSafeJSON(json))
        self.entryCount += 1
        self.levelCounts[entry.level, default: .zero] += 1
        self.firstDate = self.firstDate ?? entry.date
        self.lastDate = entry.date

        if self.launchIndexes[entry.launchID] == nil {
            self.launchIndexes[entry.launchID] = self.launches.count
            self.launches.append(HTMLExporter.Launch(id: entry.launchID, date: entry.date))
        }

        self.applyLaunchEntry(entry)
    }

    /// Берёт дату и метаданные запуска из записи о запуске, если их ещё нет
    mutating func applyLaunchEntry(_ entry: LogEntry) {
        guard
            LaunchInfo.isLaunchEntry(entry),
            let index = self.launchIndexes[entry.launchID],
            self.launches[index].metadata == nil
        else {
            return
        }

        self.launches[index].date = entry.date
        self.launches[index].metadata = entry.metadata
    }
}

// MARK: - Константы

private extension HTMLExporter.Builder {
    enum Constants {
        /// Начало данных страницы до порога медленных запросов
        static let dataStart = "{\"format\":\"moth-export\",\"version\":1,\"slowThreshold\":"

        /// Часть данных страницы между порогом и часовым поясом
        static let timeZoneStart = ",\"timeZone\":"

        /// Начало списка записей
        static let entriesStart = ",\"entries\":["

        /// Разделитель записей
        static let separator = ","

        /// Конец списка записей и начало списка запусков
        static let launchesStart = "],\"launches\":"

        /// Конец данных страницы
        static let dataEnd = "}"
    }
}
