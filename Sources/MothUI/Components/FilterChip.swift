#if os(iOS)
import SwiftUI

/// Капсула фильтра
struct FilterChip: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Локализованный заголовок
    private let title: String

    /// Выбран ли чип
    private let isSelected: Bool

    /// Показывается ли шеврон после заголовка
    private let showsChevron: Bool

    /// Действие по нажатию
    private let action: () -> Void

    /// Создаёт капсулу фильтра
    init(
        title: String,
        isSelected: Bool,
        showsChevron: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.showsChevron = showsChevron
        self.action = action
    }

    /// Содержимое капсулы
    var body: some View {
        return Button(action: self.action) {
            self.capsule
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(self.isSelected ? AccessibilityTraits.isSelected : [])
    }
}

// MARK: - Капсула

private extension FilterChip {
    /// Заголовок с шевроном на подложке капсулы
    @ViewBuilder
    var capsule: some View {
        let colors = self.theme.colors
        let content = HStack(spacing: Constants.spacing) {
            Text(self.title)

            if self.showsChevron {
                Image(systemName: Constants.chevronName)
                    .font(self.theme.fonts.caption.weight(Font.Weight.bold))
            }
        }
        .font(self.theme.fonts.subheadline.weight(Font.Weight.medium))
        .foregroundColor(self.isSelected ? colors.onAccent : colors.secondaryText)
        .padding(.horizontal, Constants.horizontalPadding)
        .frame(minHeight: Constants.height)

        if self.isSelected {
            content.background(colors.accent, in: Capsule())
        } else {
            content.mothGlass(in: Capsule())
        }
    }
}

// MARK: - Константы

private extension FilterChip {
    enum Constants {
        /// Название символа шеврона
        static let chevronName = "chevron.down"

        /// Расстояние между заголовком и шевроном
        static let spacing = 5.0

        /// Горизонтальный отступ
        static let horizontalPadding = 13.0

        /// Высота капсулы
        static let height = 32.0
    }
}

// MARK: - Превью

#if DEBUG
struct FilterChip_Previews: PreviewProvider {
    static var previews: some View {
        ForEach([ColorScheme.light, ColorScheme.dark], id: \.self) { scheme in
            HStack {
                FilterChip(title: "Ошибки", isSelected: true, action: {})
                FilterChip(
                    title: "Категория",
                    isSelected: false,
                    showsChevron: true,
                    action: {}
                )
            }
            .padding()
            .preferredColorScheme(scheme)
        }
    }
}
#endif
#endif
