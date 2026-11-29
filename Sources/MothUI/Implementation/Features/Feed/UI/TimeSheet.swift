#if os(iOS)
import MothCore
import SwiftUI

/// Шторка «Время»
struct TimeSheet: View {
    /// Тема из окружения
    @Environment(\.mothTheme) private var theme

    /// Часовой пояс времени записей
    @Environment(\.mothTimeZone) private var timeZone

    /// Закрытие шторки
    @Environment(\.dismiss) private var dismiss

    /// Модель ленты, её диапазон меняется только по «Готово»
    @ObservedObject private var model: FeedModel

    /// Диапазон, выбранный в шторке до «Готово»
    @State private var draft: Range<Date>?

    /// Начало текущего запуска для «Весь запуск», nil – ещё не прочитано
    @State private var launchStart: Date?

    /// Период полосы: текущий запуск или весь журнал
    @State private var scope = Scope.launch

    /// Сводка текущего запуска для полосы, nil – ещё не прочитана
    @State private var launchSummary: LogSummary?

    /// Быстрый диапазон, который выбрали капсулой, и посчитанный тогда диапазон
    @State private var quickChoice: (quick: QuickRange, range: Range<Date>)?

    /// Наибольшая высота шторки
    private let maxHeight: CGFloat

    /// Создаёт шторку с выбранным в ленте диапазоном и наибольшей высотой
    init(model: FeedModel, maxHeight: CGFloat) {
        self.model = model
        self.maxHeight = maxHeight
        self._draft = State(initialValue: model.range)
    }

    /// Содержимое шторки
    var body: some View {
        return VStack(alignment: HorizontalAlignment.leading, spacing: Constants.spacing) {
            self.header

            GlassSegment(items: Scope.allCases, selection: self.$scope) { scope in
                return Strings.text(scope.titleKey)
            }

            VStack(alignment: HorizontalAlignment.leading, spacing: Constants.stripSpacing) {
                self.rangeRow
                ActivityStrip(buckets: self.buckets, selection: self.$draft)
            }
            .padding(Constants.stripPadding)
            .background(self.theme.colors.surface)
            .cornerRadius(Constants.stripCornerRadius)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Constants.chipSpacing) {
                    ForEach(QuickRange.allCases, id: \.self) { quick in
                        self.chip(quick)
                    }
                }
            }
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
        .mothReportHeight()
        .frame(maxHeight: CGFloat.infinity, alignment: Alignment.top)
        .mothFittedDetent(extra: .zero, maxHeight: self.maxHeight)
        .mothSheetBackground(self.theme.colors.background)
        .task {
            await self.loadLaunchStart()
        }
        // Сводка запуска перечитывается при переключении на запуск и с каждым обновлением ленты
        .task(id: self.scope == Scope.launch ? self.model.summary : nil) {
            await self.loadLaunchSummaryIfNeeded()
        }
    }
}

// MARK: - Период полосы

extension TimeSheet {
    /// Что показывает полоса активности
    enum Scope: CaseIterable {
        /// Текущий запуск приложения
        case launch

        /// Весь журнал
        case all

        /// Ключ названия в переключателе
        var titleKey: String {
            switch self {
            case .launch:
                return Constants.launchScopeKey

            case .all:
                return Constants.allScopeKey
            }
        }
    }
}

// MARK: - Диапазон

private extension TimeSheet {
    /// Интервалы полосы выбранного периода
    var buckets: [LogSummary.Bucket] {
        switch self.scope {
        case .launch:
            return self.launchSummary?.buckets ?? []

        case .all:
            return self.model.summary?.buckets ?? []
        }
    }

    /// Выбранный диапазон с длительностью и кнопкой сброса, без выбора – подсказка
    @ViewBuilder var rangeRow: some View {
        if let draft = self.draft {
            HStack(spacing: Constants.rangeSpacing) {
                Text(verbatim: self.rangeText(draft))
                    .font(self.theme.fonts.subheadline.weight(Font.Weight.semibold))
                    .foregroundColor(self.theme.colors.primaryText)
                    .lineLimit(Constants.rangeLineLimit)
                    .minimumScaleFactor(Constants.rangeScaleFactor)

                Spacer(minLength: .zero)

                Button {
                    self.draft = nil
                } label: {
                    Image(systemName: Constants.clearIcon)
                        .foregroundColor(self.theme.colors.secondaryText)
                }
                .accessibilityLabel(Text(verbatim: Strings.text(Constants.clearRangeKey)))
            }
        } else {
            Text(verbatim: Strings.text(Constants.hintKey))
                .font(self.theme.fonts.subheadline)
                .foregroundColor(self.theme.colors.secondaryText)
        }
    }

    /// «11:05:12 – 11:10:30 · 5 мин», с датами, если диапазон не в пределах сегодняшнего дня
    func rangeText(_ range: Range<Date>) -> String {
        var calendar = Calendar.current
        calendar.timeZone = self.timeZone
        let isToday = calendar.isDateInToday(range.lowerBound)
            && calendar.isDate(range.lowerBound, inSameDayAs: range.upperBound)
        let lower = TimeFormatter(date: range.lowerBound, timeZone: self.timeZone)
        let upper = TimeFormatter(date: range.upperBound, timeZone: self.timeZone)
        let span = DurationFormatter(
            duration: range.upperBound.timeIntervalSince(range.lowerBound)
        ).span

        return String(
            format: Strings.text(Constants.rangeKey),
            isToday ? lower.time : lower.dateTime,
            isToday ? upper.time : upper.dateTime,
            span
        )
    }

    /// Читает сводку текущего запуска, когда полоса показывает запуск, ошибку показывает в ленте
    func loadLaunchSummaryIfNeeded() async {
        guard self.scope == Scope.launch else {
            return
        }

        do {
            self.launchSummary = try await self.model.launchSummary()
        } catch {
            self.model.errorText = error.localizedDescription
        }
    }
}

// MARK: - Части

private extension TimeSheet {
    /// Шапка «Сбросить» / «Время» / «Готово»
    var header: some View {
        return HStack {
            Button(Strings.text(Constants.resetKey)) {
                self.draft = nil
            }

            Spacer()

            Text(verbatim: Strings.text(Constants.titleKey))
                .font(self.theme.fonts.headline)
                .foregroundColor(self.theme.colors.primaryText)

            Spacer()

            Button {
                self.model.range = self.draft
                self.dismiss()
            } label: {
                Text(verbatim: Strings.text(Constants.doneKey))
                    .fontWeight(Font.Weight.semibold)
            }
        }
        .font(self.theme.fonts.body)
    }

    /// Капсула быстрого диапазона, выбрана, если диапазон шторки совпадает с её
    func chip(_ quick: QuickRange) -> some View {
        let range = quick.range(latest: self.latest, launchStart: self.launchStart)

        // Капсула выбрана, пока диапазон тот, что дала она: «последние 5 минут» сдвигаются
        let isSelected = self.quickChoice?.quick == quick && self.quickChoice?.range == self.draft

        return FilterChip(
            title: quick.title,
            isSelected: self.draft != nil && isSelected,
            action: {
                self.draft = range
                self.quickChoice = range.map { range in return (quick, range) }
            }
        )
        .disabled(range == nil)
    }

    /// Конец новейшего интервала сводки – сразу после новейшей записи
    var latest: Date? {
        return self.model.summary?.buckets.last?.to
    }

    /// Читает начало текущего запуска, ошибку показывает в ленте
    func loadLaunchStart() async {
        do {
            let start = try await self.model.currentLaunchStart()
            self.launchStart = start

            // Диапазон, начатый до текущего запуска, виден только на полосе всего журнала
            if let start, let draft = self.draft, draft.lowerBound < start {
                self.scope = Scope.all
            }
        } catch {
            self.model.errorText = error.localizedDescription
        }
    }
}

// MARK: - Константы

private extension TimeSheet {
    enum Constants {
        /// Ключ кнопки «Сбросить»
        static let resetKey = "time.reset"

        /// Ключ заголовка шторки
        static let titleKey = "feed.time"

        /// Ключ кнопки «Готово»
        static let doneKey = "feed.done"

        /// Ключ периода «Запуск»
        static let launchScopeKey = "time.scope.launch"

        /// Ключ периода «Весь журнал»
        static let allScopeKey = "time.scope.all"

        /// Ключ подсказки без выбранного диапазона
        static let hintKey = "time.hint"

        /// Ключ формата выбранного диапазона
        static let rangeKey = "time.range"

        /// Ключ озвучки кнопки сброса диапазона
        static let clearRangeKey = "time.clearRange"

        /// Значок сброса диапазона
        static let clearIcon = "xmark.circle.fill"

        /// Расстояние между шапкой, переключателем, полосой и капсулами
        static let spacing: CGFloat = 14

        /// Расстояние между подписью диапазона и полосой
        static let stripSpacing: CGFloat = 10

        /// Расстояние между подписью диапазона и кнопкой сброса
        static let rangeSpacing: CGFloat = 8

        /// Подпись диапазона в одну строку
        static let rangeLineLimit = 1

        /// Насколько подпись диапазона может ужаться, чтобы влезть в строку
        static let rangeScaleFactor: CGFloat = 0.8

        /// Расстояние между капсулами
        static let chipSpacing: CGFloat = 8

        /// Внутренние отступы карточки полосы
        static let stripPadding = EdgeInsets(top: 10, leading: 12, bottom: 8, trailing: 12)

        /// Скругление карточки полосы
        static let stripCornerRadius: CGFloat = 12

        /// Отступы шторки по краям
        static let horizontalPadding: CGFloat = 16

        /// Отступ шторки сверху, под ручкой
        static let topPadding: CGFloat = 20

        /// Отступ шторки снизу, над краем экрана
        static let bottomPadding: CGFloat = 16
    }
}
#endif
