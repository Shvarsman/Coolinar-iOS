import SwiftUI

/// Интерактивный выбор категории блюда на фотореалистичном скандинавском столе
/// (светлый дуб / тёмный орех) с 12 3D-блюдами в совпадающем ракурсе ~40°.
struct DiningTableCategoryPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.coolinarAccent) private var sectionAccent
    @Binding var selected: RecipeCategory

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Что это за блюдо?")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("Нажмите на подходящее блюдо на столе.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                DiningTableFlatScene(selected: $selected)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal)

                HStack(spacing: 8) {
                    CoolinarIconView(icon: .checkmarkCircle, size: CoolinarIconSize.control)
                        .foregroundStyle(sectionAccent.accent)
                    Text(selected.localizedTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                }
                .padding(.horizontal)

                Button {
                    dismiss()
                } label: {
                    Text("Готово")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(sectionAccent.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .padding(.top, 8)
            .background(CoolinarTheme.warmBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Photorealistic Oak / Walnut Dining Table Scene

private struct DiningTableFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: RecipeCategory

    private struct DishPlacement: Identifiable {
        let category: RecipeCategory
        let label: String
        /// Прозрачное поле снизу в 512×512 PNG — выравнивает дно всех блюд строго на одну плоскость стола
        let bottomGapFraction: CGFloat
        /// Ширина тени относительно размера контейнера (стакан уже, тарелки шире)
        let shadowWidthFraction: CGFloat
        var id: RecipeCategory { category }
    }

    private let rows: [(size: CGFloat, hPad: CGFloat, items: [DishPlacement])] = [
        (
            size: 64,
            hPad: 16,
            items: [
                DishPlacement(category: .breakfast, label: "Завтраки", bottomGapFraction: 0.191, shadowWidthFraction: 0.72),
                DishPlacement(category: .breadBaking, label: "Выпечка", bottomGapFraction: 0.225, shadowWidthFraction: 0.78),
                DishPlacement(category: .desserts, label: "Десерты", bottomGapFraction: 0.197, shadowWidthFraction: 0.72),
                DishPlacement(category: .drinks, label: "Напитки", bottomGapFraction: 0.070, shadowWidthFraction: 0.50)
            ]
        ),
        (
            size: 70,
            hPad: 10,
            items: [
                DishPlacement(category: .soups, label: "Супы", bottomGapFraction: 0.137, shadowWidthFraction: 0.62),
                DishPlacement(category: .mainMeat, label: "Мясо", bottomGapFraction: 0.195, shadowWidthFraction: 0.72),
                DishPlacement(category: .mainPoultry, label: "Птица", bottomGapFraction: 0.193, shadowWidthFraction: 0.74),
                DishPlacement(category: .mainFishSeafood, label: "Рыба", bottomGapFraction: 0.197, shadowWidthFraction: 0.72)
            ]
        ),
        (
            size: 76,
            hPad: 4,
            items: [
                DishPlacement(category: .saladsAndAppetizers, label: "Салаты", bottomGapFraction: 0.184, shadowWidthFraction: 0.68),
                DishPlacement(category: .mainVegetarian, label: "Веган", bottomGapFraction: 0.189, shadowWidthFraction: 0.70),
                DishPlacement(category: .sidesSauces, label: "Гарниры", bottomGapFraction: 0.191, shadowWidthFraction: 0.72),
                DishPlacement(category: .other, label: "Другое", bottomGapFraction: 0.207, shadowWidthFraction: 0.66)
            ]
        )
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Адаптивный фотореалистичный фон: светлый дуб / тёмный орех
                Image("bg_dining_table")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()

                // 3 перспективных ряда × 4 блюда строго внутри деревянной плоскости стола
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                        if rowIndex > 0 {
                            Spacer(minLength: 4)
                        }
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(row.items) { item in
                                tableDishButton(item, size: row.size)
                            }
                        }
                        .padding(.horizontal, row.hPad)
                    }
                }
                .padding(.top, geo.size.height * 0.125)
                .padding(.bottom, geo.size.height * 0.115)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.10), lineWidth: 1)
            )
        }
    }

    private func tableDishButton(_ item: DishPlacement, size: CGFloat) -> some View {
        let isSelected = selected == item.category
        let glow = item.category.adaptivePalette.glowColor
        let baseDrop = item.bottomGapFraction * size
        let shadowW = size * item.shadowWidthFraction
        let shadowH = max(7, size * 0.16)

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = item.category
            }
        } label: {
            VStack(spacing: 7) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: size * 0.86)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            if isSelected {
                                Ellipse()
                                    .fill(glow)
                                    .frame(width: size * 0.92, height: size * 0.68)
                                    .blur(radius: 12)
                                    .opacity(colorScheme == .dark ? 0.56 : 0.44)
                                    .offset(y: -4)
                            }

                            // Мягкая падающая тень вправо-вниз от света из окна сверху слева
                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.28 : 0.46) : (isSelected ? 0.14 : 0.24)))
                                .frame(width: shadowW * 1.06, height: shadowH * 1.08)
                                .blur(radius: isSelected ? 7.5 : 5.5)
                                .offset(x: 4, y: isSelected ? 3 : 2)

                            // Плотная контактная тень прямо под кромкой дна (0 зазора!)
                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.70) : (isSelected ? 0.18 : 0.38)))
                                .frame(width: isSelected ? shadowW * 0.88 : shadowW, height: shadowH * 0.82)
                                .blur(radius: isSelected ? 3.5 : 2.2)
                                .offset(y: 0)

                            DishCategoryIllustration(
                                category: item.category,
                                isAccent: isSelected,
                                size: size,
                                showShadow: false
                            )
                            .scaleEffect(isSelected ? 1.10 : 1.0, anchor: .bottom)
                            .offset(y: baseDrop + (isSelected ? -5 : 2))
                        }
                    }

                Text(item.label)
                    .font(.system(size: 10.5, weight: isSelected ? .bold : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                    .padding(.horizontal, isSelected ? 8 : 6)
                    .padding(.vertical, 2.5)
                    .background(
                        isSelected
                            ? sectionAccent.accent
                            : (colorScheme == .dark ? Color.black.opacity(0.46) : Color.white.opacity(0.76)),
                        in: Capsule()
                    )
                    .foregroundStyle(
                        isSelected
                            ? sectionAccent.foreground
                            : (colorScheme == .dark ? Color.white.opacity(0.92) : Color.black.opacity(0.84))
                    )
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.category.localizedTitle)
    }
}

// MARK: - 3D Editorial Dish Miniatures

struct DishCategoryIllustration: View {
    let category: RecipeCategory
    let isAccent: Bool
    var size: CGFloat = 68
    var showShadow: Bool = true

    init(category: RecipeCategory, isAccent: Bool = true, size: CGFloat = 68, showShadow: Bool = true) {
        self.category = category
        self.isAccent = isAccent
        self.size = size
        self.showShadow = showShadow
    }

    var body: some View {
        Image(category.illustrationAssetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .opacity(isAccent ? 1.0 : 0.96)
            .shadow(
                color: showShadow ? .black.opacity(isAccent ? 0.20 : 0.12) : .clear,
                radius: showShadow ? max(2, size * 0.08) : 0,
                y: showShadow ? max(1, size * 0.04) : 0
            )
    }
}
