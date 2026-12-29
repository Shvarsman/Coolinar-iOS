import SwiftUI

/// Интерактивный выбор категории блюда: 3 минималистичные карточки-диорамы
/// («Терраса», «Очаг», «Огород») с балансом 4 + 4 + 4 и подписями строго под полками.
struct DiningTableCategoryPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.coolinarAccent) private var sectionAccent
    @Binding var selected: RecipeCategory

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Что это за блюдо?")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("Выберите блюдо по настроению и разделу.")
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

// MARK: - Three Minimalist Atmosphere Diorama Cards (Терраса, Очаг, Огород)

private struct DiningTableFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: RecipeCategory

    private struct DioramaItem: Identifiable {
        let category: RecipeCategory
        let label: String
        let useShelfAsset: Bool
        let maxWidth: CGFloat
        let maxHeight: CGFloat
        let shadowWidth: CGFloat
        /// Прозрачное поле снизу в 512×512 PNG (0 для плотно обрезанных фронтальных `illus_shelf_*`)
        let bottomGapFraction: CGFloat
        var id: RecipeCategory { category }
    }

    private let shelfTopHeight: CGFloat = 15
    private let shelfEdgeHeight: CGFloat = 8
    private let shelfLabelHeight: CGFloat = 18
    private let shelfLabelGap: CGFloat = 4

    // 1. Терраса — 4 готовых фронтальных 3D-рендера
    private let terraceItems: [DioramaItem] = [
        DioramaItem(category: .breakfast, label: "Завтраки", useShelfAsset: true, maxWidth: 68, maxHeight: 40, shadowWidth: 52, bottomGapFraction: 0),
        DioramaItem(category: .breadBaking, label: "Выпечка", useShelfAsset: true, maxWidth: 68, maxHeight: 38, shadowWidth: 54, bottomGapFraction: 0),
        DioramaItem(category: .desserts, label: "Десерты", useShelfAsset: true, maxWidth: 64, maxHeight: 44, shadowWidth: 48, bottomGapFraction: 0),
        DioramaItem(category: .drinks, label: "Напитки", useShelfAsset: true, maxWidth: 46, maxHeight: 54, shadowWidth: 32, bottomGapFraction: 0)
    ]

    // 2. Очаг — пока текущие 3/4 миниатюры с точной компенсацией нижнего отступа
    private let hearthItems: [DioramaItem] = [
        DioramaItem(category: .soups, label: "Супы", useShelfAsset: false, maxWidth: 56, maxHeight: 56, shadowWidth: 36, bottomGapFraction: 0.137),
        DioramaItem(category: .mainMeat, label: "Мясо", useShelfAsset: false, maxWidth: 62, maxHeight: 62, shadowWidth: 44, bottomGapFraction: 0.195),
        DioramaItem(category: .mainPoultry, label: "Птица", useShelfAsset: false, maxWidth: 62, maxHeight: 62, shadowWidth: 46, bottomGapFraction: 0.193),
        DioramaItem(category: .mainFishSeafood, label: "Рыба", useShelfAsset: false, maxWidth: 62, maxHeight: 62, shadowWidth: 44, bottomGapFraction: 0.197)
    ]

    // 3. Огород — пока текущие 3/4 миниатюры с точной компенсацией нижнего отступа
    private let gardenItems: [DioramaItem] = [
        DioramaItem(category: .saladsAndAppetizers, label: "Салаты", useShelfAsset: false, maxWidth: 60, maxHeight: 60, shadowWidth: 42, bottomGapFraction: 0.184),
        DioramaItem(category: .mainVegetarian, label: "Веган", useShelfAsset: false, maxWidth: 60, maxHeight: 60, shadowWidth: 44, bottomGapFraction: 0.189),
        DioramaItem(category: .sidesSauces, label: "Гарниры", useShelfAsset: false, maxWidth: 62, maxHeight: 62, shadowWidth: 44, bottomGapFraction: 0.191),
        DioramaItem(category: .other, label: "Другое", useShelfAsset: false, maxWidth: 60, maxHeight: 60, shadowWidth: 40, bottomGapFraction: 0.207)
    ]

    var body: some View {
        VStack(spacing: 12) {
            dioramaCard(
                title: "Терраса",
                dotColor: Color(red: 0.88, green: 0.67, blue: 0.36),
                items: terraceItems,
                slotHeight: 56,
                shelfTopColors: (
                    Color(light: Color(red: 0.74, green: 0.62, blue: 0.48), dark: Color(red: 0.30, green: 0.24, blue: 0.18)),
                    Color(light: Color(red: 0.87, green: 0.77, blue: 0.63), dark: Color(red: 0.41, green: 0.33, blue: 0.25))
                ),
                shelfEdgeColors: (
                    Color(light: Color(red: 0.76, green: 0.64, blue: 0.50), dark: Color(red: 0.31, green: 0.25, blue: 0.19)),
                    Color(light: Color(red: 0.62, green: 0.50, blue: 0.37), dark: Color(red: 0.22, green: 0.17, blue: 0.13))
                ),
                borderColor: Color(light: Color(red: 0.86, green: 0.80, blue: 0.72), dark: Color.white.opacity(0.09))
            ) {
                terraceBackground
            }

            dioramaCard(
                title: "Очаг",
                dotColor: Color(red: 0.90, green: 0.45, blue: 0.24),
                items: hearthItems,
                slotHeight: 56,
                shelfTopColors: (
                    Color(light: Color(red: 0.46, green: 0.45, blue: 0.44), dark: Color(red: 0.22, green: 0.21, blue: 0.21)),
                    Color(light: Color(red: 0.58, green: 0.57, blue: 0.55), dark: Color(red: 0.30, green: 0.29, blue: 0.28))
                ),
                shelfEdgeColors: (
                    Color(light: Color(red: 0.40, green: 0.39, blue: 0.38), dark: Color(red: 0.18, green: 0.17, blue: 0.17)),
                    Color(light: Color(red: 0.29, green: 0.28, blue: 0.27), dark: Color(red: 0.11, green: 0.11, blue: 0.11))
                ),
                borderColor: Color(light: Color(red: 0.79, green: 0.76, blue: 0.73), dark: Color.white.opacity(0.09))
            ) {
                hearthBackground
            }

            dioramaCard(
                title: "Огород",
                dotColor: Color(red: 0.42, green: 0.64, blue: 0.38),
                items: gardenItems,
                slotHeight: 56,
                shelfTopColors: (
                    Color(light: Color(red: 0.66, green: 0.54, blue: 0.40), dark: Color(red: 0.26, green: 0.21, blue: 0.16)),
                    Color(light: Color(red: 0.79, green: 0.67, blue: 0.52), dark: Color(red: 0.35, green: 0.28, blue: 0.21))
                ),
                shelfEdgeColors: (
                    Color(light: Color(red: 0.67, green: 0.54, blue: 0.40), dark: Color(red: 0.26, green: 0.20, blue: 0.15)),
                    Color(light: Color(red: 0.53, green: 0.41, blue: 0.29), dark: Color(red: 0.18, green: 0.14, blue: 0.10))
                ),
                borderColor: Color(light: Color(red: 0.78, green: 0.82, blue: 0.74), dark: Color.white.opacity(0.09))
            ) {
                gardenBackground
            }
        }
    }

    // MARK: - Diorama Card Builder

    private func dioramaCard<Background: View>(
        title: String,
        dotColor: Color,
        items: [DioramaItem],
        slotHeight: CGFloat,
        shelfTopColors: (Color, Color),
        shelfEdgeColors: (Color, Color),
        borderColor: Color,
        @ViewBuilder background: () -> Background
    ) -> some View {
        let labelBand = shelfLabelHeight + shelfLabelGap
        let baseSpacer = shelfEdgeHeight + labelBand + 5 - shelfLabelHeight

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 5.5, height: 5.5)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 11)

            Spacer(minLength: 4)

            ZStack(alignment: .bottom) {
                // Полка в лёгкой 3/4-перспективе с тенью на стене и фаской
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        CoolinarPerspectiveSurface(topInset: 9)
                            .fill(
                                LinearGradient(
                                    colors: [shelfTopColors.0, shelfTopColors.1],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: shelfTopHeight)

                        CoolinarPerspectiveSurface(topInset: 9)
                            .fill(
                                LinearGradient(
                                    colors: [Color.black.opacity(colorScheme == .dark ? 0.36 : 0.14), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 5)
                    }
                    .frame(height: shelfTopHeight)

                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.40))
                            .frame(height: 1)
                        LinearGradient(
                            colors: [shelfEdgeColors.0, shelfEdgeColors.1],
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
                        color: .black.opacity(colorScheme == .dark ? 0.52 : 0.22),
                        radius: 6,
                        y: 4
                    )
                }
                .padding(.horizontal, 10)
                .padding(.bottom, labelBand)

                // 4 строго равные колонки (25% каждая), подписи строго ПОД полкой
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(items) { item in
                        dioramaButton(item, slotHeight: slotHeight, baseSpacer: baseSpacer)
                    }
                }
                .padding(.horizontal, 12)
            }
            .padding(.bottom, 9)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            background()
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        )
    }

    private func dioramaButton(
        _ item: DioramaItem,
        slotHeight: CGFloat,
        baseSpacer: CGFloat
    ) -> some View {
        let isSelected = selected == item.category
        let glow = item.category.adaptivePalette.glowColor
        let assetName = item.useShelfAsset ? item.category.shelfSceneAssetName : item.category.illustrationAssetName
        let baseDrop = item.bottomGapFraction * item.maxHeight

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = item.category
            }
        } label: {
            VStack(spacing: 0) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: slotHeight)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            if isSelected {
                                Ellipse()
                                    .fill(glow)
                                    .frame(width: item.maxWidth, height: max(28, item.maxHeight * 0.85))
                                    .blur(radius: 12)
                                    .opacity(colorScheme == .dark ? 0.56 : 0.44)
                                    .offset(y: -4)
                            }

                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.62) : (isSelected ? 0.18 : 0.34)))
                                .frame(width: isSelected ? item.shadowWidth * 0.90 : item.shadowWidth, height: 5.5)
                                .blur(radius: isSelected ? 3.5 : 2.2)
                                .offset(y: 1.5)

                            Image(assetName)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: item.maxWidth, maxHeight: item.maxHeight, alignment: .bottom)
                                .opacity(isSelected ? 1.0 : 0.96)
                                .scaleEffect(isSelected ? 1.09 : 1.0, anchor: .bottom)
                                .offset(y: baseDrop + (isSelected ? -4 : 0))
                        }
                    }

                Color.clear
                    .frame(height: baseSpacer)

                Text(item.label)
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
        .accessibilityLabel(item.category.localizedTitle)
    }

    // MARK: - Subtle Minimalist Atmosphere Backdrops

    private var terraceBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(light: Color(red: 0.980, green: 0.957, blue: 0.910), dark: Color(red: 0.133, green: 0.114, blue: 0.086)),
                    Color(light: Color(red: 0.937, green: 0.886, blue: 0.800), dark: Color(red: 0.086, green: 0.075, blue: 0.055))
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            // Мягкие диагональные лучи от перголы
            Canvas { context, size in
                let beamColor = Color.white.opacity(colorScheme == .dark ? 0.04 : 0.28)
                for i in 0..<4 {
                    let x = size.width * (0.06 + CGFloat(i) * 0.25)
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + 36, y: 0))
                    path.addLine(to: CGPoint(x: x - 28, y: size.height))
                    path.addLine(to: CGPoint(x: x - 64, y: size.height))
                    path.closeSubpath()
                    context.fill(path, with: .color(beamColor))
                }
            }
            RadialGradient(
                colors: [Color(red: 1.0, green: 0.93, blue: 0.78).opacity(colorScheme == .dark ? 0.10 : 0.34), .clear],
                center: .topLeading,
                startRadius: 8,
                endRadius: 240
            )
        }
    }

    private var hearthBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(light: Color(red: 0.918, green: 0.902, blue: 0.878), dark: Color(red: 0.114, green: 0.106, blue: 0.102)),
                    Color(light: Color(red: 0.863, green: 0.839, blue: 0.808), dark: Color(red: 0.075, green: 0.067, blue: 0.063))
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            // Деликатный тёплый отблеск очага по центру за каменной полкой
            RadialGradient(
                colors: [
                    Color(red: 1.0, green: 0.56, blue: 0.24).opacity(colorScheme == .dark ? 0.16 : 0.11),
                    .clear
                ],
                center: UnitPoint(x: 0.5, y: 0.74),
                startRadius: 12,
                endRadius: 190
            )
        }
    }

    private var gardenBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(light: Color(red: 0.933, green: 0.949, blue: 0.910), dark: Color(red: 0.094, green: 0.118, blue: 0.090)),
                    Color(light: Color(red: 0.875, green: 0.902, blue: 0.839), dark: Color(red: 0.063, green: 0.082, blue: 0.059))
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            // Еле заметные вертикальные рейки шпалеры
            Canvas { context, size in
                let step: CGFloat = 34
                var path = Path()
                var x: CGFloat = step
                while x < size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                context.stroke(
                    path,
                    with: .color(colorScheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.04)),
                    lineWidth: 0.8
                )
            }
            RadialGradient(
                colors: [Color(red: 0.84, green: 0.95, blue: 0.78).opacity(colorScheme == .dark ? 0.08 : 0.28), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 230
            )
        }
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
