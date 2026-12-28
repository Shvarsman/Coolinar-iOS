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
    let title: String
    var subtitle: String? = nil
    let macros: NutritionMacros
    var footerNote: String? = nil
    var compact: Bool = false
    var dailyCalorieLimit: Double? = nil

    private var activeLimit: Double? {
        guard let limit = dailyCalorieLimit, limit > 0 else { return nil }
        return limit
    }

    private var limitRatio: Double {
        guard let limit = activeLimit else { return 0 }
        return macros.calories / limit
    }

    private var calorieTextColor: Color {
        guard activeLimit != nil else { return .primary }
        if limitRatio >= 1.0 { return CoolinarTheme.destructive }
        if limitRatio >= 0.85 { return CoolinarTheme.warning }
        return .primary
    }

    private var progressBarColor: Color {
        if limitRatio >= 1.0 { return CoolinarTheme.destructive }
        if limitRatio >= 0.85 { return CoolinarTheme.warning }
        return CoolinarTheme.accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 12) {
            if let limit = activeLimit {
                limitHeader(limit: limit)
            } else {
                standardHeader
            }

            Divider()

            HStack(spacing: 0) {
                macroColumn(label: "Белки", value: macros.protein, color: CoolinarTheme.macroProtein)
                macroColumn(label: "Жиры", value: macros.fat, color: CoolinarTheme.macroFat)
                macroColumn(label: "Углеводы", value: macros.carbs, color: CoolinarTheme.macroCarbs)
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
        HStack(alignment: .firstTextBaseline, spacing: 8) {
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

    private func limitHeader(limit: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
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

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(NutritionFormatter.kcal(macros.calories))
                        .font(.system(size: compact ? 26 : 30, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(calorieTextColor)
                    Text("/ \(NutritionFormatter.kcal(limit)) ккал")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Text("\(Int((limitRatio * 100).rounded()))%")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(calorieTextColor)
            }

            GeometryReader { geo in
                let clamped = min(1.0, max(0.0, limitRatio))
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

    private func macroColumn(label: String, value: Double, color: Color) -> some View {
        VStack(alignment: .center, spacing: 3) {
            Text("\(NutritionFormatter.grams(value)) г")
                .font((compact ? Font.subheadline : Font.callout).weight(.bold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(color.opacity(0.75))
                .lineLimit(1)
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
