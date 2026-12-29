import SwiftUI

/// Интерактивный выбор категории блюда на скандинавском столе и верхних полках в перспективе
/// с 3D editorial-миниатюрами.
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

// MARK: - Scandinavian Dining Scene

private struct DiningTableFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: RecipeCategory

    private let wallTop = Color(
        light: Color(red: 0.962, green: 0.955, blue: 0.940),
        dark: Color(red: 0.125, green: 0.122, blue: 0.118)
    )
    private let wallBottom = Color(
        light: Color(red: 0.918, green: 0.908, blue: 0.888),
        dark: Color(red: 0.095, green: 0.093, blue: 0.090)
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
    private let tableSurfaceTop = Color(
        light: Color(red: 0.885, green: 0.822, blue: 0.740),
        dark: Color(red: 0.212, green: 0.184, blue: 0.156)
    )
    private let tableSurfaceBottom = Color(
        light: Color(red: 0.930, green: 0.875, blue: 0.800),
        dark: Color(red: 0.268, green: 0.232, blue: 0.195)
    )
    private let borderColor = Color(
        light: Color(red: 0.835, green: 0.812, blue: 0.775),
        dark: Color(red: 0.245, green: 0.235, blue: 0.220)
    )

    private let shelfTopHeight: CGFloat = 20
    private let shelfEdgeHeight: CGFloat = 8
    private let shelfLabelHeight: CGFloat = 18
    private let shelfLabelGap: CGFloat = 4

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхние дубовые полки в 3/4-перспективе (блюда стоят на дереве, подписи строго под кромкой)
            HStack(alignment: .bottom, spacing: 14) {
                perspectiveShelfGroup(topInset: 9) {
                    shelfDishButton(.breadBaking, label: "Выпечка")
                }
                .frame(width: 92)

                perspectiveShelfGroup(topInset: 12) {
                    HStack(alignment: .bottom, spacing: 4) {
                        shelfDishButton(.breakfast, label: "Завтраки")
                        shelfDishButton(.desserts, label: "Десерты")
                        shelfDishButton(.drinks, label: "Напитки")
                    }
                    .padding(.horizontal, 8)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 26)

            Spacer(minLength: 18)

            // 2. Скандинавский обеденный стол в лёгкой перспективе с контактными тенями под каждым блюдом
            VStack(spacing: 0) {
                ZStack {
                    CoolinarPerspectiveSurface(topInset: 12)
                        .fill(
                            LinearGradient(
                                colors: [tableSurfaceTop, tableSurfaceBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            CoolinarPerspectiveSurface(topInset: 12)
                                .stroke(Color.white.opacity(colorScheme == .dark ? 0.09 : 0.48), lineWidth: 1)
                        )

                    VStack(spacing: 18) {
                        HStack(alignment: .bottom, spacing: 6) {
                            tableDishButton(.soups, label: "Супы")
                            tableDishButton(.mainMeat, label: "Мясо")
                            tableDishButton(.mainPoultry, label: "Птица")
                            tableDishButton(.mainFishSeafood, label: "Рыба")
                        }
                        .padding(.horizontal, 14)

                        HStack(alignment: .bottom, spacing: 6) {
                            tableDishButton(.saladsAndAppetizers, label: "Салаты")
                            tableDishButton(.mainVegetarian, label: "Веган")
                            tableDishButton(.sidesSauces, label: "Гарниры")
                            tableDishButton(.other, label: "Другое")
                        }
                        .padding(.horizontal, 10)
                    }
                    .padding(.top, 18)
                    .padding(.bottom, 14)
                }

                // Передняя дубовая кромка стола
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.45))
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
                    colors: [Color.white.opacity(colorScheme == .dark ? 0.06 : 0.42), .clear],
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
                        .frame(height: 7)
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
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.50 : 0.20), radius: 6, y: 4)
            }
            .padding(.bottom, labelBand)

            content()
        }
    }

    private func shelfDishButton(_ category: RecipeCategory, label: String) -> some View {
        let isSelected = selected == category
        let glow = category.adaptivePalette.glowColor
        let labelBand = shelfLabelHeight + shelfLabelGap
        let baseSpacer = shelfEdgeHeight + labelBand + 6 - shelfLabelHeight

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    if isSelected {
                        Circle()
                            .fill(glow)
                            .frame(width: 56, height: 56)
                            .blur(radius: 12)
                            .opacity(colorScheme == .dark ? 0.55 : 0.45)
                            .offset(y: -4)
                    }

                    contactShadow(width: 44, height: 7.5, isSelected: isSelected)
                        .offset(y: 3)

                    DishCategoryIllustration(
                        category: category,
                        isAccent: isSelected,
                        size: 56,
                        showShadow: false
                    )
                    .scaleEffect(isSelected ? 1.12 : 1.0)
                    .offset(y: isSelected ? -4 : 3)
                }
                .frame(height: 58, alignment: .bottom)

                Color.clear
                    .frame(height: baseSpacer)

                Text(label)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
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
                            .frame(width: 56, height: 56)
                            .blur(radius: 12)
                            .opacity(colorScheme == .dark ? 0.55 : 0.45)
                            .offset(y: -3)
                    }

                    contactShadow(width: 46, height: 8.5, isSelected: isSelected)
                        .offset(y: 2)

                    DishCategoryIllustration(
                        category: category,
                        isAccent: isSelected,
                        size: 56,
                        showShadow: false
                    )
                    .scaleEffect(isSelected ? 1.12 : 1.0)
                    .offset(y: isSelected ? -4 : 0)
                }
                .frame(height: 60, alignment: .bottom)

                Text(label)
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
        .accessibilityLabel(category.localizedTitle)
    }

    private func contactShadow(width: CGFloat, height: CGFloat, isSelected: Bool) -> some View {
        Ellipse()
            .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.54) : (isSelected ? 0.18 : 0.30)))
            .frame(width: isSelected ? width * 0.90 : width, height: height)
            .blur(radius: isSelected ? 4.5 : 3.0)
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
