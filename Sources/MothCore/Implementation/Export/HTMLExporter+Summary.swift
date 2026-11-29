import Foundation

// MARK: - Сводка без JavaScript

extension HTMLExporter {
    /// Сводка для страницы без JavaScript: число записей и запусков, версии, период и уровни
    static func summaryHTML(of builder: Builder) -> String {
        let locale = Locale(identifier: builder.language)
        let counts = String(
            format: Text.counts,
            builder.entryCount.formatted(.number.locale(locale)),
            builder.launches.count.formatted(.number.locale(locale))
        )
        
        let versions = HTMLExporter.versionsText(of: builder.launches)
       
        let facts = [versions, HTMLExporter.periodText(of: builder)]
            .compactMap { fact in return fact }
            .joined(separator: Constants.factSeparator)
      
        let levels: [(String, LogLevel)] = [
            (Text.errors, .error),
            (Text.warnings, .warning),
            (Text.info, .info),
            (Text.debug, .debug),
        ]
       
        let titles = levels
            .map { level in return "<dt>\(HTMLExporter.escaped(level.0))</dt>" }
            .joined()
      
        let values = levels
            .map { level in
                let count = builder.levelCounts[level.1] ?? .zero

                return "<dd>\(count.formatted(.number.locale(locale)))</dd>"
            }
            .joined()

        return """
        <div class="nojs"><h2>\(HTMLExporter.escaped(counts))</h2>\
        <p>\(HTMLExporter.escaped(facts))</p><dl>\(titles)\(values)</dl>\
        <p>\(HTMLExporter.escaped(Text.openInBrowser))</p></div>
        """
    }
}

// MARK: - Части сводки

private extension HTMLExporter {
    /// Версии приложения по запускам без повторов, например App 1.2 (45) → 1.3 (46)
    static func versionsText(of launches: [Launch]) -> String? {
        var versions: [String] = []

        for launch in launches {
            guard let version = launch.metadata?[LaunchInfo.appVersionKey] else {
                continue
            }

            let build = launch.metadata?[LaunchInfo.buildKey].map { build in return " (\(build))" }
            let text = version + (build ?? String())

            if versions.last != text {
                versions.append(text)
            }
        }

        guard versions.isEmpty == false else {
            return nil
        }

        return Text.app + Constants.appSeparator
            + versions.joined(separator: Constants.versionSeparator)
    }

    /// Период записей в часовом поясе устройства
    static func periodText(of builder: Builder) -> String? {
        guard let first = builder.firstDate, let last = builder.lastDate else {
            return nil
        }

        let formatter = DateIntervalFormatter()
        formatter.locale = Locale(identifier: builder.language)
        formatter.timeZone = builder.timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .short

        return formatter.string(from: first, to: last)
    }
}

// MARK: - Константы

private extension HTMLExporter {
    enum Constants {
        /// Разделитель фактов в строке сводки
        static let factSeparator = " · "

        /// Разделитель подписи и версий
        static let appSeparator = " "

        /// Разделитель версий разных запусков
        static let versionSeparator = " → "
    }
}
