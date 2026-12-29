import SwiftUI
import UIKit

enum RecipePrepTimeFormatter {
    static func formatted(_ minutes: Int?) -> String {
        guard let minutes, minutes > 0 else {
            return "—"
        }
        if minutes < 60 {
            return "\(minutes) мин"
        }
        let h = minutes / 60
        let m = minutes % 60
        if m == 0 {
            return "\(h) ч"
        }
        return "\(h)ч \(m)мин"
    }

    static func displayParts(for minutes: Int?) -> (main: String, unit: String) {
        guard let minutes, minutes > 0 else {
            return ("—", "не указано")
        }
        if minutes < 60 {
            return ("\(minutes)", "мин")
        }
        let h = minutes / 60
        let m = minutes % 60
        if m == 0 {
            return ("\(h)", h == 1 ? "час" : (h < 5 ? "часа" : "часов"))
        }
        return ("\(h)ч \(m)мин", "")
    }
}

/// Единая Bento-плитка для параметров рецепта (2×2 сетка).
struct RecipeBentoTile<Content: View>: View {
    let title: String
    let subtitle: String
    var subtitleColor: Color = .primary
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.4)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 2)

            content()
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .center)

            Spacer(minLength: 2)

            Text(subtitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(subtitleColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .frame(height: 132)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }
}

/// Плашка сложности со звёздами (1 — Лёгкий, 2 — Средний, 3 — Сложный).
/// В режиме редактирования нажатие на 1-ю, 2-ю или 3-ю звезду сразу меняет сложность.
struct RecipeDifficultyCard: View {
    let difficulty: RecipeDifficulty
    var onSelect: ((RecipeDifficulty) -> Void)? = nil

    private let levels: [RecipeDifficulty] = [.easy, .medium, .hard]

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("СЛОЖНОСТЬ")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.4)

                Text(difficulty.localizedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }

            Spacer()

            HStack(spacing: 8) {
                ForEach(Array(levels.enumerated()), id: \.element) { idx, level in
                    let starIndex = idx + 1
                    let isFilled = starIndex <= difficulty.starCount

                    if let onSelect {
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                                onSelect(level)
                            }
                        } label: {
                            CoolinarIconView(icon: isFilled ? .starFill : .star, size: CoolinarIconSize.toolbar)
                                .foregroundStyle(isFilled ? CoolinarTheme.warning : Color.secondary.opacity(0.35))
                                .scaleEffect(isFilled ? 1.05 : 1.0)
                                .frame(width: 36, height: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(level.localizedTitle)
                    } else {
                        CoolinarIconView(icon: isFilled ? .starFill : .star, size: CoolinarIconSize.control)
                            .foregroundStyle(isFilled ? CoolinarTheme.warning : Color.secondary.opacity(0.35))
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }
}

/// Системное колёсико выбора времени приготовления (Часы + Минуты + быстрые пресеты).
struct PrepTimePickerSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    @State private var hours: Int
    @State private var minutes: Int
    @State private var contentHeight: CGFloat = 352
    let onConfirm: (Int?) -> Void

    private let presets: [(label: String, totalMinutes: Int)] = [
        ("10 мин", 10),
        ("15 мин", 15),
        ("30 мин", 30),
        ("45 мин", 45),
        ("1 ч", 60),
        ("1.5 ч", 90)
    ]

    init(initialMinutes: Int?, onConfirm: @escaping (Int?) -> Void) {
        let total = max(0, initialMinutes ?? 30)
        _hours = State(initialValue: min(12, total / 60))
        _minutes = State(initialValue: total % 60)
        self.onConfirm = onConfirm
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack(spacing: 0) {
                    Picker("Часы", selection: $hours) {
                        ForEach(0...12, id: \.self) { h in
                            Text("\(h) ч").tag(h)
                        }
                    }
                    .pickerStyle(.wheel)

                    Picker("Минуты", selection: $minutes) {
                        ForEach(0...59, id: \.self) { m in
                            Text("\(m) мин").tag(m)
                        }
                    }
                    .pickerStyle(.wheel)
                }
                .frame(height: 170)
                .padding(.horizontal)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(presets, id: \.totalMinutes) { preset in
                        let currentTotal = hours * 60 + minutes
                        let isSelected = currentTotal == preset.totalMinutes
                        Button {
                            hours = preset.totalMinutes / 60
                            minutes = preset.totalMinutes % 60
                        } label: {
                            Text(preset.label)
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? sectionAccent.accent : CoolinarTheme.neutralSoft,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
            .padding(.top, 8)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                contentHeight = max(320, newHeight + 68)
            }
            .navigationTitle("Время приготовления")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button("Сбросить") {
                        onConfirm(nil)
                        dismiss()
                    }
                    .foregroundStyle(.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        let total = hours * 60 + minutes
                        onConfirm(total > 0 ? total : nil)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
    }
}
