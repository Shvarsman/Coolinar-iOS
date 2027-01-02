import SwiftUI

enum NutritionFormatter {
    static func kcal(_ value: Double) -> String {
        "\(Int(value.rounded()))"
    }

    static func grams(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded >= 10 || rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded.rounded()))"
        }
        return String(format: "%.1f", rounded)
    }

    static func compactSummary(_ macros: NutritionMacros) -> String {
        "\(kcal(macros.calories)) ккал · Б \(grams(macros.protein)) · Ж \(grams(macros.fat)) · У \(grams(macros.carbs))"
    }
}

/// Двухъярусная карточка КБЖУ:
/// сверху калории (с опциональным прогрессом по дневному лимиту),
/// снизу — 3 просторные центрированные колонки Б/Ж/У с едиными цветами.
struct NutritionSummaryCard: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    let title: String
    var subtitle: String? = nil
    let macros: NutritionMacros
    var footerNote: String? = nil
    var compact: Bool = false
    var dailyCalorieLimit: Double? = nil
    var targets: NutritionTargets? = nil

    private var effectiveTargets: NutritionTargets {
        if let targets, targets.hasAnyTarget {
            return targets
        }
        if let limit = dailyCalorieLimit, limit > 0 {
            return NutritionTargets(calories: limit, calorieMode: .limit)
        }
        return .empty
    }

    private var activeCalorieTarget: Double? {
        guard let value = effectiveTargets.calories, value > 0 else { return nil }
        return value
    }

    private var calorieStatus: NutrientProgressStatus {
        NutritionGoalEngine.calorieStatus(
            actual: macros.calories,
            target: activeCalorieTarget,
            mode: effectiveTargets.calorieMode
        )
    }

    private var calorieRatio: Double {
        guard let target = activeCalorieTarget else { return 0 }
        return macros.calories / target
    }

    private var calorieTextColor: Color {
        switch calorieStatus {
        case .noTarget, .inProgress: return .primary
        case .onTrack: return CoolinarTheme.positive
        case .approaching: return CoolinarTheme.warning
        case .exceeded: return CoolinarTheme.destructive
        }
    }

    private var progressBarColor: Color {
        switch calorieStatus {
        case .noTarget, .inProgress: return sectionAccent.accent
        case .onTrack: return CoolinarTheme.positive
        case .approaching: return CoolinarTheme.warning
        case .exceeded: return CoolinarTheme.destructive
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 12) {
            if let target = activeCalorieTarget {
                limitHeader(target: target, mode: effectiveTargets.calorieMode)
            } else {
                standardHeader
            }

            Divider()

            HStack(spacing: 10) {
                macroColumn(
                    label: "Белки",
                    value: macros.protein,
                    target: effectiveTargets.protein,
                    isMinimumGoal: true,
                    color: CoolinarTheme.macroProtein
                )
                macroColumn(
                    label: "Жиры",
                    value: macros.fat,
                    target: effectiveTargets.fat,
                    isMinimumGoal: false,
                    color: CoolinarTheme.macroFat
                )
                macroColumn(
                    label: "Углеводы",
                    value: macros.carbs,
                    target: effectiveTargets.carbs,
                    isMinimumGoal: false,
                    color: CoolinarTheme.macroCarbs
                )
            }

            if let footerNote, !footerNote.isEmpty {
                Text(footerNote)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(compact ? 14 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous)
        )
    }

    private var standardHeader: some View {
        HStack(alignment: (subtitle == nil || subtitle?.isEmpty == true) ? .center : .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .tracking(0.3)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(NutritionFormatter.kcal(macros.calories))
                    .font(.system(size: compact ? 26 : 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                Text("ккал")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func limitHeader(target: Double, mode: CalorieTargetMode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .tracking(0.3)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 6)

                Text(mode.localizedTitle.lowercased())
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(CoolinarTheme.neutralSoft, in: Capsule())
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(NutritionFormatter.kcal(macros.calories))
                        .font(.system(size: compact ? 26 : 30, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(calorieTextColor)
                    Text("/ \(NutritionFormatter.kcal(target)) ккал")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Text("\(Int((calorieRatio * 100).rounded()))%")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(calorieTextColor)
            }

            GeometryReader { geo in
                let clamped = min(1.0, max(0.0, calorieRatio))
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(CoolinarTheme.neutralSoft)
                    if clamped > 0 {
                        Capsule()
                            .fill(progressBarColor)
                            .frame(width: max(6, geo.size.width * clamped))
                    }
                }
            }
            .frame(height: 6)
        }
    }

    private func macroColumn(
        label: String,
        value: Double,
        target: Double?,
        isMinimumGoal: Bool,
        color: Color
    ) -> some View {
        let status = NutritionGoalEngine.macroStatus(actual: value, target: target, isMinimumGoal: isMinimumGoal)
        let barColor: Color = {
            switch status {
            case .onTrack: return CoolinarTheme.positive
            case .approaching: return CoolinarTheme.warning
            case .exceeded: return CoolinarTheme.destructive
            case .noTarget, .inProgress: return color
            }
        }()

        return VStack(alignment: .center, spacing: 4) {
            if let target, target > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(NutritionFormatter.grams(value))
                        .font((compact ? Font.subheadline : Font.callout).weight(.bold).monospacedDigit())
                        .foregroundStyle(status == .onTrack ? CoolinarTheme.positive : color)
                    Text("/\(NutritionFormatter.grams(target)) г")
                        .font(.caption2.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(color.opacity(0.75))
                    .lineLimit(1)

                GeometryReader { geo in
                    let clamped = min(1.0, max(0.0, value / target))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(CoolinarTheme.neutralSoft)
                        if clamped > 0 {
                            Capsule()
                                .fill(barColor)
                                .frame(width: max(4, geo.size.width * clamped))
                        }
                    }
                }
                .frame(height: 4)
                .padding(.horizontal, 4)
            } else {
                Text("\(NutritionFormatter.grams(value)) г")
                    .font((compact ? Font.subheadline : Font.callout).weight(.bold).monospacedDigit())
                    .foregroundStyle(color)
                    .lineLimit(1)
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(color.opacity(0.75))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

/// Компактная капсула с КБЖУ в единых цветах Б/Ж/У (для редактора рецепта и подбора ингредиентов).
struct NutritionCompactBadge: View {
    let macros: NutritionMacros
    var prefix: String = "≈ "
    var suffix: String = ""

    var body: some View {
        HStack(spacing: 4) {
            Text("\(prefix)\(NutritionFormatter.kcal(macros.calories)) ккал")
                .foregroundStyle(.primary)
            Text("·")
                .foregroundStyle(.secondary)
            Text("Б \(NutritionFormatter.grams(macros.protein))")
                .foregroundStyle(CoolinarTheme.macroProtein)
            Text("·")
                .foregroundStyle(.secondary)
            Text("Ж \(NutritionFormatter.grams(macros.fat))")
                .foregroundStyle(CoolinarTheme.macroFat)
            Text("·")
                .foregroundStyle(.secondary)
            Text("У \(NutritionFormatter.grams(macros.carbs))")
                .foregroundStyle(CoolinarTheme.macroCarbs)
            if !suffix.isEmpty {
                Text(suffix)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption.weight(.medium).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(CoolinarTheme.neutralSoft, in: Capsule())
    }
}

/// Шторка настройки дневного лимита калорий (используется и с Главной, и из Профиля).
struct DailyCalorieLimitEditorSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let currentLimit: Double?
    let onSave: (Double?) -> Void

    @State private var limitText: String
    private let presets = [1500, 1800, 2000, 2200, 2500]

    init(currentLimit: Double?, onSave: @escaping (Double?) -> Void) {
        self.currentLimit = currentLimit
        self.onSave = onSave
        _limitText = State(initialValue: currentLimit.map { String(Int($0.rounded())) } ?? "")
    }

    private var parsedLimit: Double? {
        let normalized = limitText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Дневной лимит калорий")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack {
                        TextField("Например, 2000", text: $limitText)
                            .keyboardType(.numberPad)
                            .font(.system(size: 28, weight: .bold).monospacedDigit())
                            .accessibilityIdentifier("nutrition.calorieLimitField")
                        Text("ккал")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }

                    Text("При 85% лимита число и полоса станут жёлтыми, при 100% и выше — красными.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .coolinarCardStyle()

                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        let isSelected = limitText == "\(preset)"
                        Button {
                            limitText = "\(preset)"
                        } label: {
                            Text("\(preset)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    isSelected ? sectionAccent.accent : CoolinarTheme.cardSurface,
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("nutrition.caloriePreset.\(preset)")
                    }
                }

                VStack(spacing: 10) {
                    Button {
                        onSave(parsedLimit)
                        dismiss()
                    } label: {
                        Text("Сохранить лимит")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(parsedLimit != nil ? sectionAccent.foreground : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(parsedLimit != nil ? sectionAccent.accent : Color.gray.opacity(0.4), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(parsedLimit == nil)
                    .accessibilityIdentifier("nutrition.saveCalorieLimitButton")

                    if currentLimit != nil {
                        Button(role: .destructive) {
                            onSave(nil)
                            dismiss()
                        } label: {
                            Text("Убрать лимит")
                                .font(.subheadline.weight(.medium))
                        }
                        .accessibilityIdentifier("nutrition.clearCalorieLimitButton")
                    }
                }

                Spacer()
            }
            .padding()
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Лимит калорий")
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
