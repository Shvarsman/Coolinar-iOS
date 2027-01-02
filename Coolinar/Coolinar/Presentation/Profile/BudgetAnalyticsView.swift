import SwiftUI

struct BudgetAnalyticsView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Bindable var viewModel: ProfileAndBudgetViewModel
    @State private var isShowingLimitEditor = false
    private let ruLocale = Locale(identifier: "ru_RU")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                budgetLimitCard
                wasteSummaryCard
                weeklyComparisonCard
                monthlyComparisonCard
                categoriesCard
                recentPurchasesCard
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Бюджет и статистика")
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton()
        .task {
            await viewModel.load()
        }
        .sheet(isPresented: $isShowingLimitEditor) {
            BudgetLimitEditorSheet(
                initialPeriod: viewModel.settings.budgetPeriod,
                weeklyLimit: viewModel.settings.weeklyBudgetLimit,
                monthlyLimit: viewModel.settings.monthlyBudgetLimit,
                currencySymbol: viewModel.currencySymbol,
                onSave: { period, limit in
                    Task { await viewModel.setBudgetLimit(limit, for: period) }
                }
            )
        }
    }

    private var budgetLimitCard: some View {
        let summary = viewModel.budgetSummary
        let tint = healthTint(summary.healthState)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Лимит бюджета")
                        .font(.headline)
                    Text(periodRangeLabel(summary.bounds, period: summary.period))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(summary.limit == nil ? "Задать" : "Настроить") {
                    isShowingLimitEditor = true
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .accessibilityIdentifier("budget.editLimitButton")
            }

            Picker("Период", selection: Binding(
                get: { viewModel.settings.budgetPeriod },
                set: { newPeriod in
                    Task { await viewModel.setBudgetPeriod(newPeriod) }
                }
            )) {
                ForEach(BudgetPeriod.allCases, id: \.self) { period in
                    Text(period.localizedTitle).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("budget.periodPicker")

            if let limit = summary.limit {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(formatAmount(summary.actualSpent))")
                                .font(.title2.weight(.bold).monospacedDigit())
                            Text("из \(formatAmount(limit)) \(viewModel.currencySymbol)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        let percent = Int(((summary.progressRatio ?? 0) * 100).rounded())
                        Text("\(percent)%")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(tint.opacity(0.14), in: Capsule())
                    }

                    GeometryReader { geo in
                        let clamped = min(1.0, max(0.0, summary.progressRatio ?? 0))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color(uiColor: .tertiarySystemFill))
                            Capsule()
                                .fill(tint)
                                .frame(width: clamped > 0 ? max(8, geo.size.width * clamped) : 0)
                        }
                    }
                    .frame(height: 10)
                }

                Divider()

                HStack(spacing: 12) {
                    if let remaining = summary.remainingTotal {
                        metricColumn(
                            title: remaining >= 0 ? "Осталось" : "Перерасход",
                            value: "\(formatAmount(abs(remaining))) \(viewModel.currencySymbol)",
                            subtitle: nil,
                            color: remaining >= 0 ? CoolinarTheme.positive : CoolinarTheme.destructive,
                            accessibilityID: "budget.remainingValue"
                        )
                    }

                    if let perDay = summary.remainingPerDay {
                        metricColumn(
                            title: "На день",
                            value: "\(formatAmount(perDay)) \(viewModel.currencySymbol)",
                            subtitle: "на \(summary.bounds.remainingDaysIncludingToday) дн.",
                            color: .primary,
                            accessibilityID: "budget.perDayValue"
                        )
                    }

                    metricColumn(
                        title: "Прогноз",
                        value: "~\(formatAmount(summary.projectedTotal)) \(viewModel.currencySymbol)",
                        subtitle: summary.plannedRemainingCost > 0 ? "с учётом меню" : "по темпу трат",
                        color: tint,
                        accessibilityID: "budget.forecastValue"
                    )
                }

                Text(statusHintText(summary))
                    .font(.caption)
                    .foregroundStyle(tint == CoolinarTheme.positive ? .secondary : tint)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Укажите лимит на \(summary.period.genitiveTitle), чтобы видеть прогресс, остаток на день и прогноз трат.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button {
                        isShowingLimitEditor = true
                    } label: {
                        Text("Задать лимит")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(sectionAccent.foreground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(sectionAccent.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("budget.setLimitButton")
                }
            }
        }
        .coolinarCardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("budget.limitCard")
    }

    private func metricColumn(
        title: String,
        value: String,
        subtitle: String?,
        color: Color,
        accessibilityID: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityIdentifier(accessibilityID)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func healthTint(_ state: BudgetHealthState) -> Color {
        switch state {
        case .noLimit: return .secondary
        case .onTrack: return CoolinarTheme.positive
        case .warning: return CoolinarTheme.warning
        case .exceeded: return CoolinarTheme.destructive
        }
    }

    private func statusHintText(_ summary: BudgetSummary) -> String {
        switch summary.healthState {
        case .noLimit:
            return ""
        case .exceeded:
            let over = abs(summary.remainingTotal ?? 0)
            return "Лимит превышен на \(formatAmount(over)) \(viewModel.currencySymbol)."
        case .warning:
            if let delta = summary.projectedDelta, delta > 0.5 {
                return "При текущем темпе превысите лимит примерно на \(formatAmount(delta)) \(viewModel.currencySymbol)."
            }
            return "Вы уже близки к лимиту на \(summary.period.genitiveTitle)."
        case .onTrack:
            return "В рамках лимита — запас сохраняется."
        }
    }

    private func periodRangeLabel(_ bounds: BudgetPeriodBounds, period: BudgetPeriod) -> String {
        switch period {
        case .week:
            let lastDay = Calendar.current.date(byAdding: .day, value: -1, to: bounds.endExclusive) ?? bounds.start
            let startText = bounds.start.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale))
            let endText = lastDay.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale))
            return "\(startText) – \(endText)"
        case .month:
            return bounds.start.formatted(.dateTime.month(.wide).year().locale(ruLocale)).capitalized
        }
    }

    private func formatAmount(_ value: Double) -> String {
        "\(Int(value.rounded()))"
    }

    private var wasteSummaryCard: some View {
        let waste = viewModel.wasteSummary

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Потери (испорчено)")
                        .font(.headline)
                    Text(waste.period.localizedTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if waste.itemCount > 0 {
                    Text("\(waste.itemCount) поз.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CoolinarTheme.destructive)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(CoolinarTheme.destructive.opacity(0.14), in: Capsule())
                }
            }

            if waste.itemCount == 0 {
                Text("За эту \(waste.period == .week ? "неделю" : "месяц") потерь нет — всё использовано вовремя.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(formatAmount(waste.totalLoss)) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(waste.totalLoss > 0 ? CoolinarTheme.destructive : .primary)
                        .accessibilityIdentifier("budget.wasteLossValue")

                    if let share = waste.shareOfSpent {
                        Text("\(Int((share * 100).rounded()))% от трат")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }

                Divider()

                ForEach(waste.records.prefix(5)) { record in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(record.itemName)
                                .font(.subheadline.weight(.medium))
                            HStack(spacing: 4) {
                                Text(UnitConverter.formatBaseQuantity(record.quantityInBaseUnit, baseUnit: record.baseUnit))
                                Text("• \(record.reason.localizedTitle)")
                                Text("• \(record.wastedAt.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale)))")
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if record.estimatedLoss > 0 {
                            Text("−\(formatAmount(record.estimatedLoss)) \(viewModel.currencySymbol)")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(CoolinarTheme.destructive)
                        }
                    }

                    if record.id != waste.records.prefix(5).last?.id {
                        Divider()
                    }
                }
            }
        }
        .coolinarCardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("budget.wasteCard")
    }

    private var weeklyComparisonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Неделя")
                .font(.headline)

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("План по меню")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("~\(Int(viewModel.plannedWeeklyCost.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Факт за 7 дней")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(viewModel.actualWeeklySpent.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .coolinarCardStyle()
    }

    private var monthlyComparisonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Месяц")
                    .font(.headline)
                Spacer()
                if viewModel.previousMonthSpent > 0 {
                    let delta = viewModel.actualMonthlySpent - viewModel.previousMonthSpent
                    let percent = Int(((delta / viewModel.previousMonthSpent) * 100).rounded())
                    Text(percent >= 0 ? "+\(percent)%" : "\(percent)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(percent > 0 ? CoolinarTheme.warning : CoolinarTheme.positive)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (percent > 0 ? CoolinarTheme.warning : CoolinarTheme.positive).opacity(0.14),
                            in: Capsule()
                        )
                }
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Текущий месяц")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(viewModel.actualMonthlySpent.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Прошлый месяц")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(viewModel.previousMonthSpent.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .coolinarCardStyle()
    }

    private var categoriesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Траты по категориям (месяц)")
                .font(.headline)

            if viewModel.spendingByCategory.isEmpty {
                Text("Пока нет записей о покупках за этот месяц")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.spendingByCategory) { entry in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(entry.category.localizedTitle)
                                .font(.subheadline)
                            Spacer()
                            Text("\(Int(entry.amount.rounded())) \(viewModel.currencySymbol)")
                                .font(.subheadline.weight(.semibold))
                        }
                        ProgressView(value: min(1, max(0, entry.share)))
                            .tint(sectionAccent.accent)
                    }
                }
            }
        }
        .coolinarCardStyle()
    }

    private var recentPurchasesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("История покупок")
                .font(.headline)

            if viewModel.recentPurchases.isEmpty {
                Text("Покупки с ценами появятся здесь после переноса из списка покупок в холодильник.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.recentPurchases.prefix(15)) { record in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(record.itemName)
                                .font(.subheadline.weight(.medium))
                            Text(record.purchasedAt.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(ruLocale)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(Int(record.totalPrice.rounded())) \(viewModel.currencySymbol)")
                            .font(.subheadline.weight(.semibold))
                    }
                    if record.id != viewModel.recentPurchases.prefix(15).last?.id {
                        Divider()
                    }
                }
            }
        }
        .coolinarCardStyle()
    }
}

private struct BudgetLimitEditorSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let weeklyLimit: Double?
    let monthlyLimit: Double?
    let currencySymbol: String
    let onSave: (BudgetPeriod, Double?) -> Void

    @State private var selectedPeriod: BudgetPeriod
    @State private var amountText: String

    init(
        initialPeriod: BudgetPeriod,
        weeklyLimit: Double?,
        monthlyLimit: Double?,
        currencySymbol: String,
        onSave: @escaping (BudgetPeriod, Double?) -> Void
    ) {
        self.weeklyLimit = weeklyLimit
        self.monthlyLimit = monthlyLimit
        self.currencySymbol = currencySymbol
        self.onSave = onSave
        _selectedPeriod = State(initialValue: initialPeriod)
        let current = initialPeriod == .week ? weeklyLimit : monthlyLimit
        _amountText = State(initialValue: current.map { String(Int($0.rounded())) } ?? "")
    }

    private var presets: [Int] {
        selectedPeriod == .week ? [50, 100, 150, 200] : [200, 400, 600, 800]
    }

    private var parsedAmount: Double? {
        let normalized = amountText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else { return nil }
        return value
    }

    private var existingLimitForSelectedPeriod: Double? {
        selectedPeriod == .week ? weeklyLimit : monthlyLimit
    }

    private var estimatedPerDay: Int? {
        guard let parsedAmount else { return nil }
        let days = BudgetEngine.periodBounds(for: selectedPeriod).totalDays
        return Int((parsedAmount / Double(days)).rounded())
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Picker("Период", selection: $selectedPeriod) {
                    ForEach(BudgetPeriod.allCases, id: \.self) { period in
                        Text(period.localizedTitle).tag(period)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedPeriod) { _, newPeriod in
                    let limit = newPeriod == .week ? weeklyLimit : monthlyLimit
                    amountText = limit.map { String(Int($0.rounded())) } ?? ""
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Лимит на \(selectedPeriod.genitiveTitle)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack {
                        TextField("Например, 100", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 28, weight: .bold).monospacedDigit())
                            .accessibilityIdentifier("budget.limitAmountField")
                        Text(currencySymbol)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }

                    if let estimatedPerDay {
                        Text("≈ \(estimatedPerDay) \(currencySymbol) в день")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .coolinarCardStyle()

                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            amountText = "\(preset)"
                        } label: {
                            Text("\(preset)")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    amountText == "\(preset)"
                                        ? sectionAccent.accent
                                        : CoolinarTheme.cardSurface,
                                    in: Capsule()
                                )
                                .foregroundStyle(amountText == "\(preset)" ? sectionAccent.foreground : .primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("budget.preset.\(preset)")
                    }
                }

                VStack(spacing: 10) {
                    Button {
                        onSave(selectedPeriod, parsedAmount)
                        dismiss()
                    } label: {
                        Text("Сохранить лимит")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(parsedAmount != nil ? sectionAccent.foreground : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(parsedAmount != nil ? sectionAccent.accent : Color.gray.opacity(0.4), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(parsedAmount == nil)
                    .accessibilityIdentifier("budget.saveLimitButton")

                    if existingLimitForSelectedPeriod != nil {
                        Button(role: .destructive) {
                            onSave(selectedPeriod, nil)
                            dismiss()
                        } label: {
                            Text("Убрать лимит")
                                .font(.subheadline.weight(.medium))
                        }
                        .accessibilityIdentifier("budget.clearLimitButton")
                    }
                }

                Spacer()
            }
            .padding()
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Лимит бюджета")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
