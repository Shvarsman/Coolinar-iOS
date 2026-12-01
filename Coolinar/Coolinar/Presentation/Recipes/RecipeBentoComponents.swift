import SwiftUI
import UIKit

enum RecipePrepTimeFormatter {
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
        return (String(format: "%d:%02d", h, m), "ч : мин")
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
struct RecipeDifficultyCard: View {
    let difficulty: RecipeDifficulty
    var onSelect: ((RecipeDifficulty) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("СЛОЖНОСТЬ")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.4)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(1...3, id: \.self) { idx in
                        Image(systemName: idx <= difficulty.starCount ? "star.fill" : "star")
                            .font(.subheadline)
                            .foregroundStyle(idx <= difficulty.starCount ? CoolinarTheme.warmAmber : Color.secondary.opacity(0.35))
                    }
                    Text(difficulty.localizedTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.leading, 4)
                }
            }

            if let onSelect {
                HStack(spacing: 8) {
                    ForEach(RecipeDifficulty.allCases, id: \.self) { level in
                        let isSelected = level == difficulty
                        Button {
                            withAnimation(.snappy) {
                                onSelect(level)
                            }
                        } label: {
                            VStack(spacing: 4) {
                                HStack(spacing: 2) {
                                    ForEach(1...3, id: \.self) { idx in
                                        Image(systemName: idx <= level.starCount ? "star.fill" : "star")
                                            .font(.caption2)
                                            .foregroundStyle(
                                                isSelected
                                                    ? .white
                                                    : (idx <= level.starCount ? CoolinarTheme.warmAmber : .secondary.opacity(0.4))
                                            )
                                    }
                                }
                                Text(level.localizedTitle)
                                    .font(.caption.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? CoolinarTheme.olive : Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .foregroundStyle(isSelected ? .white : .primary)
                        }
                        .buttonStyle(.plain)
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
    @Environment(\.dismiss) private var dismiss

    @State private var hours: Int
    @State private var minutes: Int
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

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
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
                                    isSelected ? CoolinarTheme.olive : Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .foregroundStyle(isSelected ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                Spacer()
            }
            .padding(.top, 8)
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
                    .foregroundStyle(CoolinarTheme.olive)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
