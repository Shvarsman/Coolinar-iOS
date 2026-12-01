import SwiftUI

/// Интерактивный выбор категории блюда на минималистичном flat-столе и буфетной полке:
/// верхняя полка (выпечка, десерты, напитки) и накрытый стол (супы, горячее, салаты, гарниры, другое).
struct DiningTableCategoryPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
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
                    .padding(.horizontal)

                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CoolinarTheme.olive)
                    Text(selected.localizedTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                }
                .padding(.horizontal)

                Spacer(minLength: 4)

                Button {
                    dismiss()
                } label: {
                    Text("Готово")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(CoolinarTheme.olive, in: Capsule())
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

// MARK: - Flat Dining Scene

private struct DiningTableFlatScene: View {
    @Binding var selected: RecipeCategory

    private let wallColor = Color(
        light: Color(red: 0.945, green: 0.953, blue: 0.941),
        dark: Color(red: 0.118, green: 0.125, blue: 0.118)
    )
    private let shelfColor = Color(
        light: Color(red: 0.855, green: 0.867, blue: 0.847),
        dark: Color(red: 0.220, green: 0.231, blue: 0.216)
    )
    private let tableColor = Color(
        light: Color(red: 0.906, green: 0.914, blue: 0.898),
        dark: Color(red: 0.165, green: 0.173, blue: 0.161)
    )
    private let borderColor = Color(
        light: Color(red: 0.808, green: 0.820, blue: 0.796),
        dark: Color(red: 0.255, green: 0.267, blue: 0.247)
    )
    private let darkBody = Color(
        light: Color(red: 0.180, green: 0.192, blue: 0.180),
        dark: Color(red: 0.282, green: 0.294, blue: 0.278)
    )
    private let midBody = Color(
        light: Color(red: 0.322, green: 0.337, blue: 0.318),
        dark: Color(red: 0.412, green: 0.427, blue: 0.404)
    )

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя зона: Печь (Выпечка) + Барная стойка (Десерты, Напитки, Алкоголь)
            HStack(alignment: .bottom, spacing: 12) {
                // Пекарная печь слева
                VStack(spacing: 0) {
                    dishButton(.breadBaking, label: "Выпечка") {
                        bakeryOvenIcon(isSelected: selected == .breadBaking)
                    }
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(shelfColor)
                        .frame(height: 8)
                }
                .frame(width: 96)

                // Барная стойка справа
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 8) {
                        dishButton(.desserts, label: "Десерты") {
                            dessertIcon(isSelected: selected == .desserts)
                        }
                        dishButton(.drinksNonAlcohol, label: "Напитки") {
                            softDrinkIcon(isSelected: selected == .drinksNonAlcohol)
                        }
                        dishButton(.drinksAlcohol, label: "Алкоголь") {
                            wineIcon(isSelected: selected == .drinksAlcohol)
                        }
                    }
                    .padding(.horizontal, 8)

                    // Столешница бара
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(shelfColor)
                        .frame(height: 8)

                    // Основание барной стойки
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(tableColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(borderColor, lineWidth: 1)
                        )
                        .overlay {
                            HStack(spacing: 24) {
                                Capsule().fill(borderColor).frame(width: 3, height: 14)
                                Capsule().fill(borderColor).frame(width: 3, height: 14)
                                Capsule().fill(borderColor).frame(width: 3, height: 14)
                            }
                        }
                        .frame(height: 22)
                        .padding(.horizontal, 8)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 20)

            Spacer(minLength: 18)

            // 2. Обеденный стол (верхний ряд — супы и горячее)
            VStack(spacing: 14) {
                HStack(alignment: .bottom, spacing: 10) {
                    dishButton(.soups, label: "Супы") {
                        soupIcon(isSelected: selected == .soups)
                    }
                    dishButton(.mainMeat, label: "Мясо") {
                        meatIcon(isSelected: selected == .mainMeat)
                    }
                    dishButton(.mainPoultry, label: "Птица") {
                        poultryIcon(isSelected: selected == .mainPoultry)
                    }
                    dishButton(.mainFishSeafood, label: "Рыба") {
                        fishIcon(isSelected: selected == .mainFishSeafood)
                    }
                }
                .padding(.horizontal, 12)

                // 3. Передний край стола (салаты, вегетарианское, гарниры, другое)
                HStack(alignment: .bottom, spacing: 10) {
                    dishButton(.saladsAndAppetizers, label: "Салаты") {
                        saladIcon(isSelected: selected == .saladsAndAppetizers)
                    }
                    dishButton(.mainVegetarian, label: "Веган") {
                        veggieBowlIcon(isSelected: selected == .mainVegetarian)
                    }
                    dishButton(.sidesSauces, label: "Гарниры") {
                        sidesIcon(isSelected: selected == .sidesSauces)
                    }
                    dishButton(.other, label: "Другое") {
                        clocheIcon(isSelected: selected == .other)
                    }
                }
                .padding(.horizontal, 12)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(
                tableColor,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(borderColor, lineWidth: 1.5)
            )
            .padding(.horizontal, 10)

            // Ножки стола (декоративные)
            HStack {
                RoundedRectangle(cornerRadius: 3).fill(shelfColor).frame(width: 10, height: 18)
                Spacer()
                RoundedRectangle(cornerRadius: 3).fill(shelfColor).frame(width: 10, height: 18)
            }
            .padding(.horizontal, 34)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .background(
            wallColor,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(borderColor.opacity(0.6), lineWidth: 1)
        )
    }

    private func dishButton<Content: View>(
        _ category: RecipeCategory,
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isSelected = selected == category
        let isDimmed = !isSelected

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 5) {
                content()
                    .frame(height: 48, alignment: .bottom)

                Text(label)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? CoolinarTheme.olive : .secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? CoolinarTheme.olive.opacity(0.14) : Color.clear,
                        in: Capsule()
                    )
            }
            .frame(maxWidth: .infinity)
            .scaleEffect(isSelected ? 1.09 : 1.0, anchor: .bottom)
            .opacity(isDimmed ? 0.62 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.localizedTitle)
    }

    // MARK: - Flat Dish Vector Shapes

    private func bakeryOvenIcon(isSelected: Bool) -> some View {
        ZStack {
            // Корпус печи
            UnevenRoundedRectangle(
                topLeadingRadius: 18,
                bottomLeadingRadius: 6,
                bottomTrailingRadius: 6,
                topTrailingRadius: 18
            )
            .fill(isSelected ? CoolinarTheme.olive : darkBody)
            .frame(width: 72, height: 52)

            // Окно печи с румяным хлебом внутри
            UnevenRoundedRectangle(
                topLeadingRadius: 12,
                bottomLeadingRadius: 4,
                bottomTrailingRadius: 4,
                topTrailingRadius: 12
            )
            .fill(isSelected ? CoolinarTheme.warmAmber.opacity(0.35) : Color.black.opacity(0.35))
            .frame(width: 50, height: 32)
            .overlay(alignment: .bottom) {
                ZStack {
                    Capsule()
                        .fill(CoolinarTheme.warmAmber)
                        .frame(width: 34, height: 15)
                    HStack(spacing: 4) {
                        Capsule().fill(Color.white.opacity(0.45)).frame(width: 2.5, height: 7).rotationEffect(.degrees(20))
                        Capsule().fill(Color.white.opacity(0.45)).frame(width: 2.5, height: 7).rotationEffect(.degrees(20))
                    }
                }
                .padding(.bottom, 4)
            }
            .padding(.top, 6)
        }
    }

    private func dessertIcon(isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            Circle().fill(CoolinarTheme.warmAmber).frame(width: 7, height: 7)
            UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 8)
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 36, height: 20)
                .overlay(
                    Rectangle().fill(Color.white.opacity(0.3)).frame(height: 3)
                )
            RoundedRectangle(cornerRadius: 2).fill(darkBody).frame(width: 44, height: 4)
            Rectangle().fill(darkBody).frame(width: 6, height: 8)
            Capsule().fill(darkBody).frame(width: 24, height: 4)
        }
    }

    private func softDrinkIcon(isSelected: Bool) -> some View {
        ZStack(alignment: .topTrailing) {
            Rectangle()
                .fill(CoolinarTheme.warmAmber)
                .frame(width: 3, height: 16)
                .rotationEffect(.degrees(18))
                .offset(x: -4, y: -6)

            VStack(spacing: 0) {
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 3)
                    .fill(isSelected ? CoolinarTheme.olive : midBody)
                    .frame(width: 26, height: 34)
                    .overlay(alignment: .top) {
                        Circle().fill(Color.white.opacity(0.3)).frame(width: 7, height: 7).padding(.top, 5)
                    }
            }
        }
    }

    private func wineIcon(isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 2)
                .fill(isSelected ? CoolinarTheme.olive.opacity(0.25) : midBody.opacity(0.25))
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 2)
                        .stroke(darkBody, lineWidth: 2)
                )
                .overlay(alignment: .bottom) {
                    UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 0)
                        .fill(isSelected ? CoolinarTheme.warmAmber : darkBody)
                        .frame(height: 12)
                        .padding(2)
                }
                .frame(width: 22, height: 24)
            Rectangle().fill(darkBody).frame(width: 3, height: 14)
            Capsule().fill(darkBody).frame(width: 18, height: 3)
        }
    }

    private func soupIcon(isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 5) {
                Capsule().fill(midBody.opacity(0.5)).frame(width: 3, height: 8)
                Capsule().fill(midBody.opacity(0.5)).frame(width: 3, height: 10)
                Capsule().fill(midBody.opacity(0.5)).frame(width: 3, height: 7)
            }
            UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 3)
                .fill(isSelected ? CoolinarTheme.olive : darkBody)
                .frame(width: 48, height: 22)
                .overlay(alignment: .top) {
                    Capsule().fill(CoolinarTheme.warmAmber).frame(width: 36, height: 4).padding(.top, 2)
                }
            Capsule().fill(midBody).frame(width: 34, height: 3)
        }
    }

    private func meatIcon(isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? CoolinarTheme.warmAmber : midBody)
                    .frame(width: 42, height: 22)
                HStack(spacing: 6) {
                    Capsule().fill(darkBody.opacity(0.5)).frame(width: 3, height: 12).rotationEffect(.degrees(25))
                    Capsule().fill(darkBody.opacity(0.5)).frame(width: 3, height: 12).rotationEffect(.degrees(25))
                    Capsule().fill(darkBody.opacity(0.5)).frame(width: 3, height: 12).rotationEffect(.degrees(25))
                }
            }
            Capsule().fill(darkBody).frame(width: 52, height: 5)
        }
    }

    private func poultryIcon(isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: -4) {
                Circle()
                    .fill(isSelected ? CoolinarTheme.warmAmber : midBody)
                    .frame(width: 24, height: 22)
                Capsule()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: 16, height: 6)
            }
            Capsule().fill(darkBody).frame(width: 50, height: 5)
        }
    }

    private func fishIcon(isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: -2) {
                Capsule()
                    .fill(isSelected ? CoolinarTheme.olive : midBody)
                    .frame(width: 36, height: 18)
                    .overlay(alignment: .leading) {
                        Circle().fill(Color.white).frame(width: 4, height: 4).padding(.leading, 6)
                    }
                TriangleTail()
                    .fill(isSelected ? CoolinarTheme.olive : midBody)
                    .frame(width: 12, height: 14)
            }
            Capsule().fill(darkBody).frame(width: 52, height: 5)
        }
    }

    private func saladIcon(isSelected: Bool) -> some View {
        VStack(spacing: -4) {
            HStack(spacing: 3) {
                Circle().fill(CoolinarTheme.olive).frame(width: 13, height: 13)
                Circle().fill(CoolinarTheme.warmAmber).frame(width: 11, height: 11)
                Circle().fill(CoolinarTheme.olive).frame(width: 12, height: 12)
            }
            UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 3)
                .fill(isSelected ? CoolinarTheme.olive : darkBody)
                .frame(width: 46, height: 20)
        }
    }

    private func veggieBowlIcon(isSelected: Bool) -> some View {
        VStack(spacing: -3) {
            HStack(spacing: 4) {
                Capsule().fill(CoolinarTheme.olive).frame(width: 14, height: 10)
                Circle().fill(CoolinarTheme.warmAmber).frame(width: 10, height: 10)
            }
            UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 3)
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 46, height: 20)
        }
    }

    private func sidesIcon(isSelected: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 4) {
            UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 2)
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 28, height: 16)
            UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 2)
                .fill(CoolinarTheme.warmAmber)
                .frame(width: 16, height: 12)
        }
    }

    private func clocheIcon(isSelected: Bool) -> some View {
        VStack(spacing: 1) {
            Circle().fill(darkBody).frame(width: 7, height: 7)
            UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 22)
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 44, height: 22)
            Capsule().fill(darkBody).frame(width: 52, height: 5)
        }
    }
}

private struct TriangleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: 0))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
