import SwiftUI

/// Интерактивный выбор категории блюда в едином скандинавском архитектурном стиле с кухней:
/// верхние дубовые полки с 4 фронтальными 3D-блюдами (Выпечка, Завтраки, Десерты, Напитки)
/// и чистый обеденный стол снизу под 8 основных блюд.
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
                    Text("Нажмите на подходящее блюдо на полке или на столе.")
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

// MARK: - Scandinavian Shelf + Table Scene

private struct DiningTableFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: RecipeCategory

    private struct TableDishPlacement: Identifiable {
        let category: RecipeCategory
        let label: String
        /// Прозрачное поле снизу в 512×512 PNG — выравнивает донышки ровно на линию контактной тени
        let bottomGapFraction: CGFloat
        let shadowWidthFraction: CGFloat
        var id: RecipeCategory { category }
    }

    private let wallTop = Color(
        light: Color(red: 0.965, green: 0.960, blue: 0.950),
        dark: Color(red: 0.128, green: 0.128, blue: 0.125)
    )
    private let wallBottom = Color(
        light: Color(red: 0.916, green: 0.910, blue: 0.896),
        dark: Color(red: 0.092, green: 0.092, blue: 0.090)
    )
    private let oakTopBack = Color(
        light: Color(red: 0.725, green: 0.610, blue: 0.475),
        dark: Color(red: 0.285, green: 0.232, blue: 0.180)
    )
    private let oakTopFront = Color(
        light: Color(red: 0.855, green: 0.750, blue: 0.620),
        dark: Color(red: 0.395, green: 0.322, blue: 0.252)
    )
    private let oakEdgeTop = Color(
        light: Color(red: 0.740, green: 0.625, blue: 0.490),
        dark: Color(red: 0.295, green: 0.238, blue: 0.185)
    )
    private let oakEdgeBottom = Color(
        light: Color(red: 0.610, green: 0.495, blue: 0.368),
        dark: Color(red: 0.215, green: 0.172, blue: 0.132)
    )
    private let tableSurfaceBack = Color(
        light: Color(red: 0.878, green: 0.816, blue: 0.736),
        dark: Color(red: 0.210, green: 0.182, blue: 0.155)
    )
    private let tableSurfaceFront = Color(
        light: Color(red: 0.928, green: 0.874, blue: 0.802),
        dark: Color(red: 0.268, green: 0.232, blue: 0.195)
    )
    private let borderColor = Color(
        light: Color(red: 0.825, green: 0.806, blue: 0.774),
        dark: Color(red: 0.245, green: 0.240, blue: 0.228)
    )

    // Единая геометрия верхних полок с KitchenFlatScene
    private let shelfTopHeight: CGFloat = 16
    private let shelfEdgeHeight: CGFloat = 9
    private let shelfLabelHeight: CGFloat = 18
    private let shelfLabelGap: CGFloat = 4

    private let tableRows: [(size: CGFloat, hPad: CGFloat, items: [TableDishPlacement])] = [
        (
            size: 60,
            hPad: 14,
            items: [
                TableDishPlacement(category: .soups, label: "Супы", bottomGapFraction: 0.137, shadowWidthFraction: 0.62),
                TableDishPlacement(category: .mainMeat, label: "Мясо", bottomGapFraction: 0.195, shadowWidthFraction: 0.72),
                TableDishPlacement(category: .mainPoultry, label: "Птица", bottomGapFraction: 0.193, shadowWidthFraction: 0.74),
                TableDishPlacement(category: .mainFishSeafood, label: "Рыба", bottomGapFraction: 0.197, shadowWidthFraction: 0.72)
            ]
        ),
        (
            size: 64,
            hPad: 10,
            items: [
                TableDishPlacement(category: .saladsAndAppetizers, label: "Салаты", bottomGapFraction: 0.184, shadowWidthFraction: 0.68),
                TableDishPlacement(category: .mainVegetarian, label: "Веган", bottomGapFraction: 0.189, shadowWidthFraction: 0.70),
                TableDishPlacement(category: .sidesSauces, label: "Гарниры", bottomGapFraction: 0.191, shadowWidthFraction: 0.72),
                TableDishPlacement(category: .other, label: "Другое", bottomGapFraction: 0.207, shadowWidthFraction: 0.66)
            ]
        )
    ]

    var body: some View {
        let labelBand = shelfLabelHeight + shelfLabelGap
        let baseSpacer = shelfEdgeHeight + labelBand + 6 - shelfLabelHeight

        VStack(spacing: 0) {
            // 1. Верхние дубовые полки с 4 фронтальными 3D-блюдами (Выпечка + Завтраки, Десерты, Напитки)
            HStack(alignment: .bottom, spacing: 12) {
                perspectiveShelfGroup(topInset: 9) {
                    shelfDishButton(
                        .breadBaking,
                        label: "Выпечка",
                        maxWidth: 74,
                        maxHeight: 42,
                        shadowWidth: 62,
                        baseSpacer: baseSpacer
                    )
                    .padding(.horizontal, 6)
                }
                .frame(width: 96)

                perspectiveShelfGroup(topInset: 10) {
                    HStack(alignment: .bottom, spacing: 4) {
                        shelfDishButton(
                            .breakfast,
                            label: "Завтраки",
                            maxWidth: 72,
                            maxHeight: 42,
                            shadowWidth: 56,
                            baseSpacer: baseSpacer
                        )
                        shelfDishButton(
                            .desserts,
                            label: "Десерты",
                            maxWidth: 68,
                            maxHeight: 46,
                            shadowWidth: 54,
                            baseSpacer: baseSpacer
                        )
                        shelfDishButton(
                            .drinks,
                            label: "Напитки",
                            maxWidth: 52,
                            maxHeight: 58,
                            shadowWidth: 36,
                            baseSpacer: baseSpacer
                        )
                    }
                    .padding(.horizontal, 8)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 26)

            Spacer(minLength: 20)

            // 2. Чистый архитектурный скандинавский стол под 8 основных блюд
            VStack(spacing: 0) {
                ZStack {
                    CoolinarPerspectiveSurface(topInset: 12)
                        .fill(
                            LinearGradient(
                                colors: [tableSurfaceBack, tableSurfaceFront],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay {
                            CoolinarPerspectiveSurface(topInset: 12)
                                .stroke(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.48), lineWidth: 1)
                        }

                    VStack(spacing: 18) {
                        ForEach(Array(tableRows.enumerated()), id: \.offset) { _, row in
                            HStack(alignment: .bottom, spacing: 4) {
                                ForEach(row.items) { item in
                                    tableDishButton(item, size: row.size)
                                }
                            }
                            .padding(.horizontal, row.hPad)
                        }
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 16)
                }

                // Передняя дубовая кромка стола
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.46))
                        .frame(height: 1)
                    LinearGradient(
                        colors: [oakEdgeTop, oakEdgeBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 11)
                }
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 1,
                        bottomLeadingRadius: 8,
                        bottomTrailingRadius: 8,
                        topTrailingRadius: 1,
                        style: .continuous
                    )
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.46 : 0.16), radius: 10, y: 6)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 16)
        }
        .background {
            ZStack {
                LinearGradient(
                    colors: [wallTop, wallBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [Color.white.opacity(colorScheme == .dark ? 0.06 : 0.44), .clear],
                    center: .top,
                    startRadius: 10,
                    endRadius: 320
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(borderColor.opacity(0.65), lineWidth: 1)
        )
    }

    // MARK: - Upper Oak Wall Shelf

    private func perspectiveShelfGroup<Content: View>(
        topInset: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let labelBand = shelfLabelHeight + shelfLabelGap

        return ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    CoolinarPerspectiveSurface(topInset: topInset)
                        .fill(
                            LinearGradient(
                                colors: [oakTopBack, oakTopFront],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: shelfTopHeight)

                    CoolinarPerspectiveSurface(topInset: topInset)
                        .fill(
                            LinearGradient(
                                colors: [Color.black.opacity(colorScheme == .dark ? 0.36 : 0.15), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 6)
                }
                .frame(height: shelfTopHeight)

                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.42))
                        .frame(height: 1)
                    LinearGradient(
                        colors: [oakEdgeTop, oakEdgeBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: shelfEdgeHeight - 1)
                }
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 1,
                        bottomLeadingRadius: 3.5,
                        bottomTrailingRadius: 3.5,
                        topTrailingRadius: 1,
                        style: .continuous
                    )
                )
                .shadow(
                    color: .black.opacity(colorScheme == .dark ? 0.50 : 0.20),
                    radius: 7,
                    y: 5
                )
            }
            .padding(.bottom, labelBand)

            content()
        }
    }

    private func shelfDishButton(
        _ category: RecipeCategory,
        label: String,
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        shadowWidth: CGFloat,
        baseSpacer: CGFloat
    ) -> some View {
        let isSelected = selected == category
        let glow = category.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 0) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: maxHeight + 2)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            if isSelected {
                                Ellipse()
                                    .fill(glow)
                                    .frame(width: maxWidth, height: max(28, maxHeight * 0.9))
                                    .blur(radius: 12)
                                    .opacity(colorScheme == .dark ? 0.55 : 0.44)
                                    .offset(y: -4)
                            }

                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.40 : 0.62) : (isSelected ? 0.20 : 0.34)))
                                .frame(width: isSelected ? shadowWidth * 0.90 : shadowWidth, height: 5.5)
                                .blur(radius: isSelected ? 3.5 : 2.2)
                                .offset(y: 2)

                            Image(category.shelfSceneAssetName)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: .bottom)
                                .opacity(isSelected ? 1.0 : 0.96)
                                .scaleEffect(isSelected ? 1.08 : 1.0, anchor: .bottom)
                                .offset(y: isSelected ? -4 : 0)
                        }
                    }

                Color.clear
                    .frame(height: baseSpacer)

                Text(label)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                    .padding(.horizontal, isSelected ? 7 : 2)
                    .frame(height: shelfLabelHeight)
                    .background(
                        isSelected ? sectionAccent.accent : Color.clear,
                        in: Capsule()
                    )
                    .foregroundStyle(isSelected ? sectionAccent.foreground : .secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.localizedTitle)
    }

    // MARK: - Main Dining Table Dishes

    private func tableDishButton(_ item: TableDishPlacement, size: CGFloat) -> some View {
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
            VStack(spacing: 6) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: size * 0.86)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            if isSelected {
                                Ellipse()
                                    .fill(glow)
                                    .frame(width: size * 0.94, height: size * 0.70)
                                    .blur(radius: 12)
                                    .opacity(colorScheme == .dark ? 0.54 : 0.44)
                                    .offset(y: -3)
                            }

                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.34 : 0.56) : (isSelected ? 0.18 : 0.30)))
                                .frame(width: isSelected ? shadowW * 0.90 : shadowW, height: shadowH)
                                .blur(radius: isSelected ? 4.5 : 3.0)
                                .offset(y: 0)

                            DishCategoryIllustration(
                                category: item.category,
                                isAccent: isSelected,
                                size: size,
                                showShadow: false
                            )
                            .scaleEffect(isSelected ? 1.10 : 1.0, anchor: .bottom)
                            .offset(y: baseDrop + (isSelected ? -4 : 1))
                        }
                    }

                Text(item.label)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, isSelected ? 7 : 2)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? sectionAccent.accent : Color.clear,
                        in: Capsule()
                    )
                    .foregroundStyle(isSelected ? sectionAccent.foreground : .secondary)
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
