#if os(iOS)
import MothCore
import SwiftUI

extension LogRow {
    /// Ряд бейджей карточки, общий для строки ленты и шапки записи
    struct Badges: View {
        /// Тема из окружения
        @Environment(\.mothTheme) private var theme

        /// Бейджи по порядку
        let items: [LogRow.Badges.Item]

        /// Бейджи в ряд
        var body: some View {
            return HStack(spacing: Constants.spacing) {
                ForEach(Array(self.items.enumerated()), id: \.offset) { _, badge in
                    Badge(
                        badge.text,
                        color: self.color(for: badge.tone),
                        monospaced: badge.monospaced
                    )
                }
            }
        }
    }
}

// MARK: - Данные бейджей

extension LogRow.Badges {
    /// Тон бейджа, в цвет темы его превращает вью
    enum Tone: Equatable {
        /// Серый
        case neutral

        /// Успех
        case success

        /// Предупреждение
        case warning

        /// Ошибка
        case error

        /// Уровень записи, цвет берётся из цветов уровней темы
        case level(LogLevel)
    }

    /// Бейдж ряда: текст, тон и шрифт
    struct Item: Equatable {
        /// Текст бейджа
        let text: String

        /// Тон бейджа
        let tone: Tone

        /// Набирается ли текст моноширинным шрифтом
        let monospaced: Bool
    }
}

// MARK: - Цвета

private extension LogRow.Badges {
    /// Цвет темы для тона бейджа, серый (nil) у нейтрального
    func color(for tone: LogRow.Badges.Tone) -> Color? {
        switch tone {
        case .neutral:
            return nil

        case .success:
            return self.theme.colors.success

        case .warning:
            return self.theme.colors.levels.warning

        case .error:
            return self.theme.colors.levels.error

        case let .level(level):
            return self.theme.colors.levels.color(for: level)
        }
    }
}

// MARK: - Константы

private extension LogRow.Badges {
    enum Constants {
        /// Расстояние между бейджами
        static let spacing: CGFloat = 5
    }
}
#endif
