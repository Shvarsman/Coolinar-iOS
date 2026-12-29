import SwiftUI

/// Интерактивный выбор категории блюда на скандинавском столе и верхней полке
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
    private let oakTop = Color(
        light: Color(red: 0.825, green: 0.720, blue: 0.590),
        dark: Color(red: 0.365, green: 0.300, blue: 0.235)
    )
    private let oakEdge = Color(
        light: Color(red: 0.690, green: 0.575, blue: 0.440),
        dark: Color(red: 0.265, green: 0.215, blue: 0.165)
    )
    private let tableSurfaceTop = Color(
        light: Color(red: 0.910, green: 0.855, blue: 0.780),
        dark: Color(red: 0.235, green: 0.205, blue: 0.175)
    )
    private let tableSurfaceBottom = Color(
        light: Color(red: 0.855, green: 0.785, blue: 0.695),
        dark: Color(red: 0.175, green: 0.152, blue: 0.130)
    )
    private let borderColor = Color(
        light: Color(red: 0.835, green: 0.812, blue: 0.775),
        dark: Color(red: 0.245, green: 0.235, blue: 0.220)
    )

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя зона: Печная полка (Выпечка) + Верхняя полка (Завтраки, Десерты, Напитки)
            HStack(alignment: .bottom, spacing: 14) {
                VStack(spacing: 0) {
                    dishButton(.breadBaking, label: "Выпечка")
                    woodShelf(width: nil)
                }
                .frame(width: 90)

                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 6) {
                        dishButton(.breakfast, label: "Завтраки")
                        dishButton(.desserts, label: "Десерты")
                        dishButton(.drinks, label: "Напитки")
                    }
                    .padding(.horizontal, 6)

                    woodShelf(width: nil)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 26)

            Spacer(minLength: 18)

            // 2. Скандинавский обеденный стол
            VStack(spacing: 0) {
                VStack(spacing: 20) {
                    HStack(alignment: .bottom, spacing: 6) {
                        dishButton(.soups, label: "Супы")
                        dishButton(.mainMeat, label: "Мясо")
                        dishButton(.mainPoultry, label: "Птица")
                        dishButton(.mainFishSeafood, label: "Рыба")
                    }
                    .padding(.horizontal, 10)

                    HStack(alignment: .bottom, spacing: 6) {
                        dishButton(.saladsAndAppetizers, label: "Салаты")
                        dishButton(.mainVegetarian, label: "Веган")
                        dishButton(.sidesSauces, label: "Гарниры")
                        dishButton(.other, label: "Другое")
                    }
                    .padding(.horizontal, 10)
                }
                .padding(.top, 20)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [tableSurfaceTop, tableSurfaceBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 24,
                        bottomLeadingRadius: 4,
                        bottomTrailingRadius: 4,
                        topTrailingRadius: 24,
                        style: .continuous
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 24,
                        bottomLeadingRadius: 4,
                        bottomTrailingRadius: 4,
                        topTrailingRadius: 24,
                        style: .continuous
                    )
                    .stroke(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.45), lineWidth: 1)
                )

                // Передняя дубовая кромка стола
                LinearGradient(
                    colors: [oakTop, oakEdge],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 12)
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 2,
                        bottomLeadingRadius: 10,
                        bottomTrailingRadius: 10,
                        topTrailingRadius: 2,
                        style: .continuous
                    )
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.42 : 0.14), radius: 10, y: 6)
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

    private func woodShelf(width: CGFloat?) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.45))
                .frame(height: 1)
            LinearGradient(
                colors: [oakTop, oakEdge],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 9)
        }
        .frame(width: width)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.16), radius: 6, y: 4)
    }

    private func dishButton(_ category: RecipeCategory, label: String) -> some View {
        let isSelected = selected == category
        let glow = category.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(glow)
                            .frame(width: 56, height: 56)
                            .blur(radius: 12)
                            .opacity(colorScheme == .dark ? 0.55 : 0.48)
                    }
                    DishCategoryIllustration(
                        category: category,
                        isAccent: isSelected,
                        size: 56
                    )
                    .scaleEffect(isSelected ? 1.12 : 1.0)
                    .offset(y: isSelected ? -4 : 0)
                }
                .frame(height: 60)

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
}

// MARK: - 3D Editorial Dish Miniatures

struct DishCategoryIllustration: View {
    let category: RecipeCategory
    let isAccent: Bool
    var size: CGFloat = 68

    init(category: RecipeCategory, isAccent: Bool = true, size: CGFloat = 68) {
        self.category = category
        self.isAccent = isAccent
        self.size = size
    }

    var body: some View {
        Image(category.illustrationAssetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .opacity(isAccent ? 1.0 : 0.90)
            .shadow(
                color: .black.opacity(isAccent ? 0.20 : 0.12),
                radius: max(2, size * 0.08),
                y: max(1, size * 0.04)
            )
    }
}
