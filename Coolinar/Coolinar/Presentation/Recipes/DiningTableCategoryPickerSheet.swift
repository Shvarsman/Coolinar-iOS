import SwiftUI

/// Интерактивный выбор категории блюда на едином скандинавском дубовом столе
/// в повышенной перспективе (~35–40°), совпадающей с ракурсом всех 12 3D-миниатюр.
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

// MARK: - Unified Elevated-Perspective Scandinavian Oak Dining Table

private struct DiningTableFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: RecipeCategory

    private let roomTop = Color(
        light: Color(red: 0.962, green: 0.955, blue: 0.940),
        dark: Color(red: 0.118, green: 0.116, blue: 0.112)
    )
    private let roomBottom = Color(
        light: Color(red: 0.905, green: 0.892, blue: 0.868),
        dark: Color(red: 0.085, green: 0.084, blue: 0.080)
    )
    private let tableSurfaceBack = Color(
        light: Color(red: 0.862, green: 0.788, blue: 0.692),
        dark: Color(red: 0.205, green: 0.175, blue: 0.145)
    )
    private let tableSurfaceFront = Color(
        light: Color(red: 0.928, green: 0.868, blue: 0.788),
        dark: Color(red: 0.278, green: 0.238, blue: 0.198)
    )
    private let oakEdgeTop = Color(
        light: Color(red: 0.745, green: 0.630, blue: 0.495),
        dark: Color(red: 0.305, green: 0.246, blue: 0.190)
    )
    private let oakEdgeBottom = Color(
        light: Color(red: 0.600, green: 0.486, blue: 0.360),
        dark: Color(red: 0.205, green: 0.165, blue: 0.126)
    )
    private let plankLineColor = Color(
        light: Color(red: 0.56, green: 0.43, blue: 0.30).opacity(0.11),
        dark: Color.black.opacity(0.28)
    )
    private let borderColor = Color(
        light: Color(red: 0.825, green: 0.798, blue: 0.758),
        dark: Color(red: 0.245, green: 0.235, blue: 0.220)
    )

    private let rows: [[(category: RecipeCategory, label: String)]] = [
        [
            (.breakfast, "Завтраки"),
            (.breadBaking, "Выпечка"),
            (.desserts, "Десерты"),
            (.drinks, "Напитки")
        ],
        [
            (.soups, "Супы"),
            (.mainMeat, "Мясо"),
            (.mainPoultry, "Птица"),
            (.mainFishSeafood, "Рыба")
        ],
        [
            (.saladsAndAppetizers, "Салаты"),
            (.mainVegetarian, "Веган"),
            (.sidesSauces, "Гарниры"),
            (.other, "Другое")
        ]
    ]

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)

            // Единая дубовая столешница в повышенной перспективе (~35–40°), совпадающая с углом всех 12 тарелок
            VStack(spacing: 0) {
                ZStack {
                    // Поверхность дубового стола с деликатной текстурой досок и мягким светом окна
                    CoolinarPerspectiveSurface(topInset: 10)
                        .fill(
                            LinearGradient(
                                colors: [tableSurfaceBack, tableSurfaceFront],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay {
                            Canvas { context, size in
                                let topInset: CGFloat = 10
                                let plankCount = 5
                                var path = Path()
                                for i in 1..<plankCount {
                                    let t = CGFloat(i) / CGFloat(plankCount)
                                    let topX = topInset + (size.width - topInset * 2) * t
                                    let bottomX = size.width * t
                                    path.move(to: CGPoint(x: topX, y: 0))
                                    path.addLine(to: CGPoint(x: bottomX, y: size.height))
                                }
                                context.stroke(path, with: .color(plankLineColor), lineWidth: 1)
                            }
                            .clipShape(CoolinarPerspectiveSurface(topInset: 10))
                        }
                        .overlay {
                            RadialGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.08 : 0.36),
                                    .clear
                                ],
                                center: .topLeading,
                                startRadius: 10,
                                endRadius: 340
                            )
                            .clipShape(CoolinarPerspectiveSurface(topInset: 10))
                        }
                        .overlay {
                            CoolinarPerspectiveSurface(topInset: 10)
                                .stroke(Color.white.opacity(colorScheme == .dark ? 0.10 : 0.50), lineWidth: 1)
                        }

                    // 3 просторных ряда × 4 категории (все блюда стоят на столе с контактной тенью)
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                            if rowIndex > 0 {
                                Spacer(minLength: 8)
                            }
                            HStack(alignment: .bottom, spacing: 4) {
                                ForEach(row, id: \.category) { item in
                                    tableDishButton(item.category, label: item.label)
                                }
                            }
                            .padding(.horizontal, rowIndex == 0 ? 16 : (rowIndex == 1 ? 12 : 8))
                        }
                    }
                    .padding(.vertical, 18)
                }

                // Передняя дубовая кромка стола
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.48))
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
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.48 : 0.18), radius: 10, y: 6)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 14)
        }
        .background {
            LinearGradient(
                colors: [roomTop, roomBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(borderColor.opacity(0.65), lineWidth: 1)
        )
    }

    private func tableDishButton(_ category: RecipeCategory, label: String) -> some View {
        let isSelected = selected == category
        let glow = category.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 5) {
                ZStack(alignment: .bottom) {
                    if isSelected {
                        Circle()
                            .fill(glow)
                            .frame(width: 66, height: 66)
                            .blur(radius: 14)
                            .opacity(colorScheme == .dark ? 0.56 : 0.46)
                            .offset(y: -3)
                    }

                    contactShadow(width: 54, height: 10, isSelected: isSelected)
                        .offset(y: 3)

                    DishCategoryIllustration(
                        category: category,
                        isAccent: isSelected,
                        size: 66,
                        showShadow: false
                    )
                    .scaleEffect(isSelected ? 1.10 : 1.0)
                    .offset(y: isSelected ? -4 : 0)
                }
                .frame(height: 70, alignment: .bottom)

                Text(label)
                    .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, isSelected ? 7 : 3)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? sectionAccent.accent : Color.clear,
                        in: Capsule()
                    )
                    .foregroundStyle(isSelected ? sectionAccent.foreground : Color.primary.opacity(0.82))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.localizedTitle)
    }

    private func contactShadow(width: CGFloat, height: CGFloat, isSelected: Bool) -> some View {
        Ellipse()
            .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.56) : (isSelected ? 0.18 : 0.30)))
            .frame(width: isSelected ? width * 0.90 : width, height: height)
            .blur(radius: isSelected ? 4.5 : 3.5)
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
            .opacity(isAccent ? 1.0 : 0.94)
            .shadow(
                color: showShadow ? .black.opacity(isAccent ? 0.20 : 0.12) : .clear,
                radius: showShadow ? max(2, size * 0.08) : 0,
                y: showShadow ? max(1, size * 0.04) : 0
            )
    }
}
