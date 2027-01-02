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

enum RecipeBentoTileStyle {
    case standard
    case popOutIcon
}

/// Единая Bento-плитка для параметров рецепта (2×2 сетка).
struct RecipeBentoTile<Content: View>: View {
    let title: String
    let subtitle: String
    var subtitleColor: Color = .primary
    var adaptivePalette: ProductAdaptivePalette? = nil
    var style: RecipeBentoTileStyle = .standard
    @ViewBuilder let content: () -> Content

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch style {
        case .standard:
            standardLayout
        case .popOutIcon:
            popOutIconLayout
        }
    }

    private var standardLayout: some View {
        VStack(spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.4)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 2)

            content()
                .frame(maxWidth: .infinity, minHeight: 58, alignment: .center)

            Spacer(minLength: 2)

            Text(subtitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(subtitleColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .frame(height: 136)
        .background { cardBackground }
    }

    private var popOutIconLayout: some View {
        ZStack(alignment: .bottom) {
            // Нижняя карточка (3D-иконка выступает примерно наполовину за её верхний край)
            VStack(spacing: 0) {
                Spacer(minLength: 36)

                VStack(spacing: 2) {
                    Text(title.uppercased())
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .tracking(0.5)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 82)
            .background { cardBackground }

            // Выступающая 3D-миниатюра с компенсацией прозрачного поля сверху у PNG
            VStack(spacing: 0) {
                content()
                    .frame(width: 82, height: 82, alignment: .center)
                    .offset(y: -4)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 116)
    }

    @ViewBuilder
    private var cardBackground: some View {
        if let palette = adaptivePalette {
            LinearGradient(
                colors: [palette.topBackground, palette.bottomBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay {
                Circle()
                    .fill(palette.glowColor)
                    .frame(width: 110, height: 110)
                    .blur(radius: 28)
                    .opacity(colorScheme == .dark ? 0.28 : 0.34)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(palette.glowColor.opacity(colorScheme == .dark ? 0.22 : 0.18), lineWidth: 1)
            )
        } else {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(CoolinarTheme.cardSurface)
        }
    }
}

/// Заглушка рецепта без собственного фото: адаптивный фон под цвет 3D-миниатюры категории.
struct RecipeCategoryThumbnailPlaceholder: View {
    let category: RecipeCategory
    var iconSize: CGFloat = 82

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = category.adaptivePalette

        ZStack {
            LinearGradient(
                colors: [palette.topBackground, palette.bottomBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(palette.glowColor)
                .frame(width: iconSize * 1.45, height: iconSize * 1.45)
                .blur(radius: max(8, iconSize * 0.28))
                .opacity(colorScheme == .dark ? 0.30 : 0.38)
            DishCategoryIllustration(category: category, isAccent: true, size: iconSize)
        }
    }
}

extension RecipeCategory {
    var illustrationAssetName: String {
        switch self {
        case .breakfast: return "illus_cat_breakfast"
        case .saladsAndAppetizers: return "illus_cat_salads"
        case .soups: return "illus_cat_soups"
        case .mainMeat: return "illus_cat_meat"
        case .mainPoultry: return "illus_cat_poultry"
        case .mainFishSeafood: return "illus_cat_fish"
        case .mainVegetarian: return "illus_cat_vegetarian"
        case .sidesSauces: return "illus_cat_sides"
        case .breadBaking: return "illus_cat_bread"
        case .desserts: return "illus_cat_desserts"
        case .drinks: return "illus_cat_drinks"
        case .other: return "illus_cat_other"
        }
    }

    /// Фронтальные рендеры (на уровне глаз) специально для 4-ярусной сцены выбора категории.
    /// Бенто-карточки и заглушки рецептов продолжают использовать 3/4-миниатюры `illustrationAssetName`.
    var shelfSceneAssetName: String {
        switch self {
        case .breakfast: return "illus_shelf_breakfast"
        case .saladsAndAppetizers: return "illus_shelf_salads"
        case .soups: return "illus_shelf_soups"
        case .mainMeat: return "illus_shelf_meat"
        case .mainPoultry: return "illus_shelf_poultry"
        case .mainFishSeafood: return "illus_shelf_fish"
        case .mainVegetarian: return "illus_shelf_vegetarian"
        case .sidesSauces: return "illus_shelf_sides"
        case .breadBaking: return "illus_shelf_bread"
        case .desserts: return "illus_shelf_desserts"
        case .drinks: return "illus_shelf_drinks"
        case .other: return "illus_shelf_other"
        }
    }

    @MainActor
    var adaptivePalette: ProductAdaptivePalette {
        ProductAdaptiveColor.palette(assetName: illustrationAssetName)
    }
}

extension CookingMethod {
    var illustrationAssetName: String {
        switch self {
        case .stovetop: return "illus_method_stovetop"
        case .frying: return "illus_method_frying"
        case .oven: return "illus_method_oven"
        case .stewing: return "illus_method_stewing"
        case .steaming: return "illus_method_steaming"
        case .grill: return "illus_method_grill"
        case .slowCooker: return "illus_method_slow_cooker"
        case .airFryer: return "illus_method_air_fryer"
        case .microwave: return "illus_method_microwave"
        case .blender: return "illus_method_blender"
        case .noCook: return "illus_method_no_cook"
        }
    }

    /// Фронтальные рендеры (на уровне глаз) специально для интерактивной сцены кухни.
    /// Бенто-карточки, PDF и онбординг продолжают использовать 3/4-миниатюры `illustrationAssetName`.
    var kitchenSceneAssetName: String {
        switch self {
        case .stovetop: return "illus_kitchen_stovetop"
        case .frying: return "illus_kitchen_frying"
        case .stewing: return "illus_kitchen_stewing"
        case .steaming: return "illus_kitchen_steaming"
        case .grill: return "illus_kitchen_grill"
        case .slowCooker: return "illus_kitchen_slow_cooker"
        case .airFryer: return "illus_kitchen_air_fryer"
        case .microwave: return "illus_kitchen_microwave"
        case .blender: return "illus_kitchen_blender"
        case .oven, .noCook: return illustrationAssetName
        }
    }

    @MainActor
    var adaptivePalette: ProductAdaptivePalette {
        ProductAdaptiveColor.palette(assetName: illustrationAssetName)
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
