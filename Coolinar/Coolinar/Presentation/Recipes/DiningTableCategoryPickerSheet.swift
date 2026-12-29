import SwiftUI

/// Интерактивный выбор категории блюда на минималистичном flat-столе и верхней полке:
/// печь (выпечка) + барная полка (десерты, напитки, алкоголь) и обеденный стол с блюдами.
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
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal)

                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(selected.accentColor)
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
                        .foregroundStyle(CoolinarTheme.accentForeground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(CoolinarTheme.accent, in: Capsule())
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

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя зона: Печь (Выпечка) + Барная полка (Десерты, Напитки, Алкоголь)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(spacing: 0) {
                    dishButton(.breadBaking, label: "Выпечка")
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(shelfColor)
                        .frame(height: 8)
                }
                .frame(width: 96)

                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 8) {
                        dishButton(.desserts, label: "Десерты")
                        dishButton(.drinksNonAlcohol, label: "Напитки")
                        dishButton(.drinksAlcohol, label: "Алкоголь")
                    }
                    .padding(.horizontal, 8)

                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(shelfColor)
                        .frame(height: 8)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 28)

            Spacer(minLength: 20)

            // 2. Обеденный стол
            VStack(spacing: 0) {
                VStack(spacing: 22) {
                    HStack(alignment: .bottom, spacing: 10) {
                        dishButton(.soups, label: "Супы")
                        dishButton(.mainMeat, label: "Мясо")
                        dishButton(.mainPoultry, label: "Птица")
                        dishButton(.mainFishSeafood, label: "Рыба")
                    }
                    .padding(.horizontal, 12)

                    HStack(alignment: .bottom, spacing: 10) {
                        dishButton(.saladsAndAppetizers, label: "Салаты")
                        dishButton(.mainVegetarian, label: "Веган")
                        dishButton(.sidesSauces, label: "Гарниры")
                        dishButton(.other, label: "Другое")
                    }
                    .padding(.horizontal, 12)
                }
                .padding(.vertical, 20)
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

                // Полноценная столешница и ножки стола с перекладиной
                ZStack(alignment: .top) {
                    HStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(shelfColor)
                            .frame(width: 12, height: 76)
                        Spacer()
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(shelfColor)
                            .frame(width: 12, height: 76)
                    }
                    .padding(.horizontal, 36)

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(shelfColor.opacity(0.85))
                        .frame(height: 6)
                        .padding(.horizontal, 46)
                        .padding(.top, 46)
                }

                // Линия пола
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(borderColor.opacity(0.7))
                    .frame(height: 3)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            wallColor,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(borderColor.opacity(0.6), lineWidth: 1)
        )
    }

    private func dishButton(_ category: RecipeCategory, label: String) -> some View {
        let isSelected = selected == category

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 6) {
                DishCategoryIllustration(category: category, isAccent: isSelected)
                    .frame(height: 54, alignment: .bottom)

                Text(label)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? category.accentColor : .secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? category.accentColor.opacity(0.14) : Color.clear,
                        in: Capsule()
                    )
            }
            .frame(maxWidth: .infinity)
            .scaleEffect(isSelected ? 1.09 : 1.0, anchor: .bottom)
            .opacity(isSelected ? 1.0 : 0.62)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.localizedTitle)
    }
}

/// Переиспользуемая flat-иллюстрация категории блюда для Bento-плиток и карточек рецептов.
struct DishCategoryIllustration: View {
    let category: RecipeCategory
    var isAccent: Bool = true

    private let darkBody = Color(
        light: Color(red: 0.180, green: 0.192, blue: 0.180),
        dark: Color(red: 0.282, green: 0.294, blue: 0.278)
    )
    private let midBody = Color(
        light: Color(red: 0.322, green: 0.337, blue: 0.318),
        dark: Color(red: 0.412, green: 0.427, blue: 0.404)
    )

    var body: some View {
        switch category {
        case .breadBaking:
            ZStack {
                UnevenRoundedRectangle(
                    topLeadingRadius: 18,
                    bottomLeadingRadius: 6,
                    bottomTrailingRadius: 6,
                    topTrailingRadius: 18
                )
                .fill(isAccent ? CoolinarTheme.favorite : darkBody)
                .frame(width: 70, height: 50)

                UnevenRoundedRectangle(
                    topLeadingRadius: 12,
                    bottomLeadingRadius: 4,
                    bottomTrailingRadius: 4,
                    topTrailingRadius: 12
                )
                .fill(isAccent ? Color.black.opacity(0.52) : Color.black.opacity(0.35))
                .frame(width: 48, height: 30)
                .overlay(alignment: .bottom) {
                    ZStack {
                        Capsule()
                            .fill(CoolinarTheme.warning)
                            .frame(width: 32, height: 14)
                        HStack(spacing: 4) {
                            Capsule().fill(Color.white.opacity(0.55)).frame(width: 2.5, height: 7).rotationEffect(.degrees(20))
                            Capsule().fill(Color.white.opacity(0.55)).frame(width: 2.5, height: 7).rotationEffect(.degrees(20))
                        }
                    }
                    .padding(.bottom, 4)
                }
                .padding(.top, 6)
            }

        case .desserts:
            VStack(spacing: 0) {
                Circle().fill(CoolinarTheme.favorite).frame(width: 7, height: 7)
                UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 8)
                    .fill(isAccent ? category.accentColor : midBody)
                    .frame(width: 36, height: 20)
                    .overlay(Rectangle().fill(Color.white.opacity(0.3)).frame(height: 3))
                RoundedRectangle(cornerRadius: 2).fill(darkBody).frame(width: 44, height: 4)
                Rectangle().fill(darkBody).frame(width: 6, height: 8)
                Capsule().fill(darkBody).frame(width: 24, height: 4)
            }

        case .drinksNonAlcohol:
            ZStack(alignment: .topTrailing) {
                Rectangle()
                    .fill(CoolinarTheme.warning)
                    .frame(width: 3, height: 16)
                    .rotationEffect(.degrees(18))
                    .offset(x: -4, y: -6)

                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 3)
                    .fill(isAccent ? category.accentColor : midBody)
                    .frame(width: 26, height: 34)
                    .overlay(alignment: .top) {
                        Circle().fill(Color.white.opacity(0.3)).frame(width: 7, height: 7).padding(.top, 5)
                    }
            }

        case .drinksAlcohol:
            VStack(spacing: 0) {
                UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 2)
                    .fill(isAccent ? category.accentColor.opacity(0.25) : midBody.opacity(0.25))
                    .overlay(
                        UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 2)
                            .stroke(darkBody, lineWidth: 2)
                    )
                    .overlay(alignment: .bottom) {
                        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 0)
                            .fill(isAccent ? CoolinarTheme.favorite : darkBody)
                            .frame(height: 12)
                            .padding(2)
                    }
                    .frame(width: 22, height: 24)
                Rectangle().fill(darkBody).frame(width: 3, height: 14)
                Capsule().fill(darkBody).frame(width: 18, height: 3)
            }

        case .soups:
            VStack(spacing: 2) {
                HStack(spacing: 5) {
                    Capsule().fill(midBody.opacity(0.5)).frame(width: 3, height: 8)
                    Capsule().fill(midBody.opacity(0.5)).frame(width: 3, height: 10)
                    Capsule().fill(midBody.opacity(0.5)).frame(width: 3, height: 7)
                }
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 3)
                    .fill(isAccent ? category.accentColor : darkBody)
                    .frame(width: 48, height: 22)
                    .overlay(alignment: .top) {
                        ZStack {
                            Capsule()
                                .fill(Color(
                                    light: Color(red: 1.0, green: 0.95, blue: 0.84),
                                    dark: Color(red: 0.98, green: 0.89, blue: 0.70)
                                ))
                                .frame(width: 36, height: 4)
                            Circle()
                                .fill(CoolinarTheme.positive)
                                .frame(width: 4, height: 4)
                        }
                        .padding(.top, 2)
                    }
                Capsule().fill(midBody).frame(width: 34, height: 3)
            }

        case .mainMeat:
            VStack(spacing: 2) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isAccent ? category.accentColor : midBody)
                        .frame(width: 42, height: 22)
                    HStack(spacing: 6) {
                        Capsule().fill(darkBody.opacity(0.5)).frame(width: 3, height: 12).rotationEffect(.degrees(25))
                        Capsule().fill(darkBody.opacity(0.5)).frame(width: 3, height: 12).rotationEffect(.degrees(25))
                        Capsule().fill(darkBody.opacity(0.5)).frame(width: 3, height: 12).rotationEffect(.degrees(25))
                    }
                }
                Capsule().fill(darkBody).frame(width: 52, height: 5)
            }

        case .mainPoultry:
            VStack(spacing: 2) {
                HStack(spacing: -4) {
                    Circle()
                        .fill(isAccent ? CoolinarTheme.warning : midBody)
                        .frame(width: 24, height: 22)
                    Capsule()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 16, height: 6)
                }
                Capsule().fill(darkBody).frame(width: 50, height: 5)
            }

        case .mainFishSeafood:
            VStack(spacing: 2) {
                HStack(spacing: -2) {
                    Capsule()
                        .fill(isAccent ? category.accentColor : midBody)
                        .frame(width: 36, height: 18)
                        .overlay(alignment: .leading) {
                            Circle().fill(Color.white).frame(width: 4, height: 4).padding(.leading, 6)
                        }
                    TriangleTail()
                        .fill(isAccent ? category.accentColor : midBody)
                        .frame(width: 12, height: 14)
                }
                Capsule().fill(darkBody).frame(width: 52, height: 5)
            }

        case .saladsAndAppetizers:
            VStack(spacing: -4) {
                HStack(spacing: 3) {
                    Circle().fill(CoolinarTheme.positive).frame(width: 13, height: 13)
                    Circle().fill(CoolinarTheme.favorite).frame(width: 11, height: 11)
                    Circle().fill(CoolinarTheme.warning).frame(width: 12, height: 12)
                }
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 3)
                    .fill(isAccent ? category.accentColor : darkBody)
                    .frame(width: 46, height: 20)
            }

        case .mainVegetarian:
            VStack(spacing: -3) {
                HStack(spacing: 4) {
                    Capsule().fill(CoolinarTheme.macroCarbs).frame(width: 14, height: 10)
                    Circle().fill(CoolinarTheme.warning).frame(width: 10, height: 10)
                }
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 3)
                    .fill(isAccent ? category.accentColor : midBody)
                    .frame(width: 46, height: 20)
            }

        case .sidesSauces:
            HStack(alignment: .bottom, spacing: 4) {
                UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: 2)
                    .fill(isAccent ? category.accentColor : midBody)
                    .frame(width: 28, height: 16)
                UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 2)
                    .fill(CoolinarTheme.favorite)
                    .frame(width: 16, height: 12)
            }

        case .other:
            VStack(spacing: 1) {
                Circle().fill(darkBody).frame(width: 7, height: 7)
                UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 22)
                    .fill(isAccent ? category.accentColor : midBody)
                    .frame(width: 44, height: 22)
                Capsule().fill(darkBody).frame(width: 52, height: 5)
            }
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
