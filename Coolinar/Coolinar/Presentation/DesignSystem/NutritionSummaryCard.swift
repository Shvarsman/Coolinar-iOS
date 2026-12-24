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

/// Компактная карточка КБЖУ с пропорциональной полосой Б/Ж/У (в едином стиле Coolinar).
struct NutritionSummaryCard: View {
    let title: String
    var subtitle: String? = nil
    let macros: NutritionMacros
    var footerNote: String? = nil
    var compact: Bool = false

    private var proteinRatio: Double {
        let total = macros.protein * 4 + macros.fat * 9 + macros.carbs * 4
        guard total > 0 else { return 0 }
        return (macros.protein * 4) / total
    }

    private var fatRatio: Double {
        let total = macros.protein * 4 + macros.fat * 9 + macros.carbs * 4
        guard total > 0 else { return 0 }
        return (macros.fat * 9) / total
    }

    private var carbsRatio: Double {
        let total = macros.protein * 4 + macros.fat * 9 + macros.carbs * 4
        guard total > 0 else { return 0 }
        return (macros.carbs * 4) / total
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title.uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .tracking(0.4)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer()

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(NutritionFormatter.kcal(macros.calories))
                        .font((compact ? Font.title3 : Font.title2).weight(.bold).monospacedDigit())
                        .foregroundStyle(CoolinarTheme.olive)
                    Text("ккал")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            if !macros.isZero {
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        if proteinRatio > 0 {
                            Capsule()
                                .fill(CoolinarTheme.olive)
                                .frame(width: max(4, geo.size.width * proteinRatio - 1.5))
                        }
                        if fatRatio > 0 {
                            Capsule()
                                .fill(CoolinarTheme.warmAmber)
                                .frame(width: max(4, geo.size.width * fatRatio - 1.5))
                        }
                        if carbsRatio > 0 {
                            Capsule()
                                .fill(Color.blue.opacity(0.62))
                                .frame(width: max(4, geo.size.width * carbsRatio - 1.5))
                        }
                    }
                }
                .frame(height: 5)
            }

            HStack(spacing: 12) {
                macroColumn(label: "Белки", value: macros.protein, color: CoolinarTheme.olive)
                macroColumn(label: "Жиры", value: macros.fat, color: CoolinarTheme.warmAmber)
                macroColumn(label: "Углеводы", value: macros.carbs, color: Color.blue.opacity(0.75))
            }

            if let footerNote, !footerNote.isEmpty {
                Text(footerNote)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(compact ? 12 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous)
        )
    }

    private func macroColumn(label: String, value: Double, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text("\(NutritionFormatter.grams(value)) г")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
    }
}
