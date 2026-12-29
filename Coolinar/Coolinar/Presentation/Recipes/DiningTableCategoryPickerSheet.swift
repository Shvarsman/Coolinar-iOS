import SwiftUI

/// Интерактивный выбор категории блюда — 4-ярусная скандинавская кулинарная сцена
/// в едином архитектурном стиле с кухней способов готовки:
/// - Верхняя полка: «Салаты» и «Веган» (с зелёной веткой) слева, «Другое» справа
/// - Средний ярус: встроенная печка («Выпечка») слева, кран с полкой («Напитки») справа
/// - Столешница (3 + 1 + 2): гриль («Мясо», «Птица», «Рыба»), плита («Супы»), гарнитур («Завтраки», «Гарниры»)
/// - Нижний гарнитур: шкафы под грилем/плитой и встроенный стеклянный холодильник («Десерты»)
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
                    Text("Нажмите на нужное блюдо на кухне.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                DiningTableFlatScene(selected: $selected)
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

                Spacer(minLength: 4)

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

// MARK: - 4-Tier Scandinavian Culinary Category Scene

private struct DiningTableFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: RecipeCategory

    private let wallTop = Color(
        light: Color(red: 0.965, green: 0.960, blue: 0.950),
        dark: Color(red: 0.128, green: 0.128, blue: 0.125)
    )
    private let wallBottom = Color(
        light: Color(red: 0.916, green: 0.910, blue: 0.896),
        dark: Color(red: 0.092, green: 0.092, blue: 0.090)
    )
    private let tileLine = Color(
        light: Color.black.opacity(0.042),
        dark: Color.white.opacity(0.042)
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
    private let stoneBack = Color(
        light: Color(red: 0.828, green: 0.824, blue: 0.812),
        dark: Color(red: 0.195, green: 0.196, blue: 0.194)
    )
    private let stoneFront = Color(
        light: Color(red: 0.918, green: 0.914, blue: 0.904),
        dark: Color(red: 0.275, green: 0.276, blue: 0.273)
    )
    private let stoneEdgeTop = Color(
        light: Color(red: 0.855, green: 0.850, blue: 0.838),
        dark: Color(red: 0.220, green: 0.220, blue: 0.218)
    )
    private let stoneEdgeBottom = Color(
        light: Color(red: 0.760, green: 0.755, blue: 0.742),
        dark: Color(red: 0.155, green: 0.156, blue: 0.154)
    )
    private let golaRailColor = Color(
        light: Color(red: 0.790, green: 0.785, blue: 0.774),
        dark: Color(red: 0.105, green: 0.106, blue: 0.104)
    )
    private let cabinetTop = Color(
        light: Color(red: 0.922, green: 0.918, blue: 0.910),
        dark: Color(red: 0.175, green: 0.176, blue: 0.174)
    )
    private let cabinetBottom = Color(
        light: Color(red: 0.865, green: 0.861, blue: 0.852),
        dark: Color(red: 0.128, green: 0.130, blue: 0.128)
    )
    private let cabinetBorder = Color(
        light: Color(red: 0.795, green: 0.790, blue: 0.778),
        dark: Color(red: 0.245, green: 0.248, blue: 0.244)
    )
    private let plinthColor = Color(
        light: Color(red: 0.720, green: 0.715, blue: 0.702),
        dark: Color(red: 0.085, green: 0.086, blue: 0.085)
    )

    // Геометрия ярусов
    private let shelfTopHeight: CGFloat = 14
    private let shelfEdgeHeight: CGFloat = 8
    private let shelfLabelHeight: CGFloat = 16
    private let shelfLabelGap: CGFloat = 4

    private let counterTopHeight: CGFloat = 34
    private let counterEdgeHeight: CGFloat = 10
    private let golaRailHeight: CGFloat = 21
    private let counterLabelHeight: CGFloat = 16

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя полка (Салаты + Веган на волнистой зелёной ветке, Другое справа)
            topBranchShelfSection
                .padding(.horizontal, 14)
                .padding(.top, 16)

            Spacer(minLength: 14)

            // 2. Средний ярус: встроенная печка (Выпечка) + кран над полкой (Напитки)
            ovenAndFaucetSection
                .padding(.horizontal, 14)

            Spacer(minLength: 16)

            // 3 + 4. Основная столешница (гриль 3 + плита 1 + гарнитур 2) + нижний шкаф и холодильник (Десерты)
            lowerKitchenUnit
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
        }
        .background {
            ZStack {
                LinearGradient(
                    colors: [wallTop, wallBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                // Деликатный скандинавский плиточный фартук в рабочей зоне
                Canvas { context, size in
                    let stepX: CGFloat = 26
                    let stepY: CGFloat = 24
                    var path = Path()
                    var x: CGFloat = stepX
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: size.height * 0.28))
                        path.addLine(to: CGPoint(x: x, y: size.height * 0.69))
                        x += stepX
                    }
                    var y: CGFloat = size.height * 0.30
                    while y < size.height * 0.69 {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                        y += stepY
                    }
                    context.stroke(path, with: .color(tileLine), lineWidth: 0.75)
                }
                RadialGradient(
                    colors: [Color.white.opacity(colorScheme == .dark ? 0.06 : 0.44), .clear],
                    center: .top,
                    startRadius: 10,
                    endRadius: 300
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(cabinetBorder.opacity(0.65), lineWidth: 1)
        )
    }

    // MARK: - Tier 1: Thick Wavy Green Branch (Салаты, Веган) + Standalone Right Oak Shelf (Другое)

    private var topBranchShelfSection: some View {
        let labelBand = shelfLabelHeight + shelfLabelGap
        let baseSpacer = shelfEdgeHeight + labelBand + 5 - shelfLabelHeight
        let shelfTotalH = shelfTopHeight + shelfEdgeHeight

        return ZStack(alignment: .bottom) {
            // Фоновый слой: слева ТОЛЬКО толстая волнистая ветка, справа отдельная дубовая полка под «Другое»
            HStack(alignment: .bottom, spacing: 10) {
                WavyGreenBranchView(isDark: colorScheme == .dark)
                    .frame(maxWidth: .infinity)
                    .frame(height: shelfTotalH + 8)
                    .offset(y: 4)

                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        CoolinarPerspectiveSurface(topInset: 7)
                            .fill(
                                LinearGradient(
                                    colors: [oakTopBack, oakTopFront],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: shelfTopHeight)

                        CoolinarPerspectiveSurface(topInset: 7)
                            .fill(
                                LinearGradient(
                                    colors: [Color.black.opacity(colorScheme == .dark ? 0.34 : 0.14), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 5)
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
                        radius: 6,
                        y: 4
                    )
                }
                .frame(width: 96)
            }
            .padding(.bottom, labelBand)

            // 3 колонки: «Салаты» и «Веган» прямо на зелёной ветке, «Другое» — на дубовой полке справа
            HStack(alignment: .bottom, spacing: 2) {
                shelfCategoryButton(
                    .saladsAndAppetizers,
                    label: "Салаты",
                    useShelfAsset: false,
                    maxWidth: 48,
                    maxHeight: 48,
                    shadowWidth: 34,
                    bottomGapFraction: 0.184,
                    baseSpacer: baseSpacer
                )
                shelfCategoryButton(
                    .mainVegetarian,
                    label: "Веган",
                    useShelfAsset: false,
                    maxWidth: 48,
                    maxHeight: 48,
                    shadowWidth: 34,
                    bottomGapFraction: 0.189,
                    baseSpacer: baseSpacer
                )
                shelfCategoryButton(
                    .other,
                    label: "Другое",
                    useShelfAsset: false,
                    maxWidth: 48,
                    maxHeight: 48,
                    shadowWidth: 32,
                    bottomGapFraction: 0.207,
                    baseSpacer: baseSpacer
                )
                .frame(width: 96)
            }
        }
    }

    // MARK: - Tier 2: Wall Bread Oven (Выпечка) + Wall Faucet & Shelf (Напитки)

    private var ovenAndFaucetSection: some View {
        HStack(alignment: .bottom, spacing: 14) {
            builtInBreadOvenUnit
                .frame(maxWidth: .infinity)

            faucetDrinksUnit
                .frame(maxWidth: .infinity)
        }
    }

    private var builtInBreadOvenUnit: some View {
        let isSelected = selected == .breadBaking
        let breadGlow = RecipeCategory.breadBaking.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = .breadBaking
            }
        } label: {
            ZStack {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(breadGlow.opacity(colorScheme == .dark ? 0.36 : 0.28))
                        .blur(radius: 10)
                }

                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(light: Color(red: 0.30, green: 0.285, blue: 0.27), dark: Color(red: 0.20, green: 0.19, blue: 0.18)),
                                Color(light: Color(red: 0.20, green: 0.19, blue: 0.18), dark: Color(red: 0.125, green: 0.12, blue: 0.115))
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        VStack(spacing: 0) {
                            // Арочная топка печки с тёплым свечением и хлебом на каменном поду
                            ZStack(alignment: .bottom) {
                                UnevenRoundedRectangle(
                                    topLeadingRadius: 28,
                                    bottomLeadingRadius: 2,
                                    bottomTrailingRadius: 2,
                                    topTrailingRadius: 28,
                                    style: .continuous
                                )
                                .fill(Color(red: 0.11, green: 0.085, blue: 0.068))
                                .overlay {
                                    RadialGradient(
                                        colors: [
                                            Color(red: 1.0, green: 0.62, blue: 0.24)
                                                .opacity(isSelected ? 0.85 : 0.42),
                                            Color(red: 0.72, green: 0.34, blue: 0.10)
                                                .opacity(isSelected ? 0.45 : 0.16),
                                            .clear
                                        ],
                                        center: UnitPoint(x: 0.5, y: 0.30),
                                        startRadius: 4,
                                        endRadius: 56
                                    )
                                    .clipShape(
                                        UnevenRoundedRectangle(
                                            topLeadingRadius: 28,
                                            bottomLeadingRadius: 2,
                                            bottomTrailingRadius: 2,
                                            topTrailingRadius: 28,
                                            style: .continuous
                                        )
                                    )
                                }
                                .overlay(alignment: .bottom) {
                                    // Каменный под внутри печи
                                    Rectangle()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(red: 0.46, green: 0.41, blue: 0.36), Color(red: 0.30, green: 0.26, blue: 0.22)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: 6)
                                }

                                // Фронтальный каравай и круассан внутри печки
                                Ellipse()
                                    .fill(Color.black.opacity(0.55))
                                    .frame(width: 66, height: 6)
                                    .blur(radius: 2.5)
                                    .offset(y: -4)

                                Image(RecipeCategory.breadBaking.shelfSceneAssetName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: 78, maxHeight: 38, alignment: .bottom)
                                    .scaleEffect(isSelected ? 1.08 : 1.0, anchor: .bottom)
                                    .offset(y: isSelected ? -6 : -4)
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 9)

                            // Нижний порожек печки с подписью
                            Text("Выпечка")
                                .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                                .lineLimit(1)
                                .padding(.horizontal, isSelected ? 7 : 3)
                                .frame(height: 15)
                                .background(
                                    isSelected ? sectionAccent.accent : Color.clear,
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? sectionAccent.foreground : Color.white.opacity(0.86))
                                .frame(height: 21)
                        }
                    }
                    .frame(height: 84)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(
                                isSelected ? sectionAccent.accent : Color.black.opacity(0.40),
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.50 : 0.16), radius: 5, y: 3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RecipeCategory.breadBaking.localizedTitle)
    }

    private var faucetDrinksUnit: some View {
        let isSelected = selected == .drinks
        let drinksGlow = RecipeCategory.drinks.adaptivePalette.glowColor
        let labelBand = shelfLabelHeight + shelfLabelGap

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = .drinks
            }
        } label: {
            ZStack(alignment: .bottom) {
                // Дубовая полка
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        CoolinarPerspectiveSurface(topInset: 8)
                            .fill(
                                LinearGradient(
                                    colors: [oakTopBack, oakTopFront],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: shelfTopHeight)

                        CoolinarPerspectiveSurface(topInset: 8)
                            .fill(
                                LinearGradient(
                                    colors: [Color.black.opacity(colorScheme == .dark ? 0.34 : 0.14), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 5)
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
                        radius: 6,
                        y: 4
                    )
                }
                .padding(.bottom, labelBand)

                // Г-образный кран, закреплённый прямо НА правой части полки
                ShelfMountedFaucetView(isActive: isSelected)
                    .frame(height: 68)
                    .padding(.bottom, labelBand + shelfEdgeHeight + 6)
                    .allowsHitTesting(false)

                // Стакан прямо под носиком крана + подпись под полкой
                VStack(spacing: 0) {
                    ZStack(alignment: .bottom) {
                        if isSelected {
                            Ellipse()
                                .fill(drinksGlow)
                                .frame(width: 48, height: 48)
                                .blur(radius: 12)
                                .opacity(colorScheme == .dark ? 0.56 : 0.46)
                                .offset(y: -4)
                        }

                        Ellipse()
                            .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.60) : (isSelected ? 0.18 : 0.34)))
                            .frame(width: isSelected ? 30 : 34, height: 5.5)
                            .blur(radius: isSelected ? 3.5 : 2.2)
                            .offset(y: 2)

                        Image(RecipeCategory.drinks.shelfSceneAssetName)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 44, maxHeight: 46, alignment: .bottom)
                            .scaleEffect(isSelected ? 1.09 : 1.0, anchor: .bottom)
                            .offset(y: isSelected ? -4 : 0)
                    }
                    .frame(height: 48, alignment: .bottom)
                    .offset(x: -10)

                    Color.clear
                        .frame(height: shelfEdgeHeight + 5 + shelfLabelGap)

                    Text("Напитки")
                        .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                        .lineLimit(1)
                        .padding(.horizontal, isSelected ? 7 : 2)
                        .frame(height: shelfLabelHeight)
                        .background(
                            isSelected ? sectionAccent.accent : Color.clear,
                            in: Capsule()
                        )
                        .foregroundStyle(isSelected ? sectionAccent.foreground : .secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RecipeCategory.drinks.localizedTitle)
    }

    // MARK: - Tier 3 + 4: Countertop (Grill 3 + Burner 1 + Counter 2) + Lower Cabinet & Built-In Fridge

    private var lowerKitchenUnit: some View {
        let baseLiftFromBottom = golaRailHeight + counterEdgeHeight + 9
        let labelBottomPadding = (golaRailHeight - counterLabelHeight) / 2
        let baseSpacer = baseLiftFromBottom - (labelBottomPadding + counterLabelHeight)

        return VStack(spacing: 0) {
            // Столешница + встроенный гриль + 1 конфорка + Gola-рейка с 6 подписями
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    ZStack(alignment: .bottom) {
                        CoolinarPerspectiveSurface(topInset: 10)
                            .fill(
                                LinearGradient(
                                    colors: [stoneBack, stoneFront],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: counterTopHeight)

                        VStack {
                            CoolinarPerspectiveSurface(topInset: 10)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.black.opacity(colorScheme == .dark ? 0.34 : 0.12), .clear],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(height: 8)
                            Spacer(minLength: 0)
                        }
                        .frame(height: counterTopHeight)

                        // Встроенный гриль (колонки 0–2 = 50%) и одиночная конфорка (колонка 3 = 16.7%)
                        GeometryReader { geo in
                            let innerW = geo.size.width - 6
                            let colW = innerW / 6.0
                            let grillW = colW * 3 - 4
                            let grillCenterX = 3 + colW * 1.5
                            let burnerW = colW - 2
                            let burnerCenterX = 3 + colW * 3.5

                            builtInGrillZone(width: grillW)
                                .position(x: grillCenterX, y: counterTopHeight / 2 + 1)

                            singleBurnerZone(width: burnerW)
                                .position(x: burnerCenterX, y: counterTopHeight / 2 + 1)
                        }
                        .frame(height: counterTopHeight)
                    }
                    .frame(height: counterTopHeight)

                    // Передний свес столешницы
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.65))
                            .frame(height: 1)
                        LinearGradient(
                            colors: [stoneEdgeTop, stoneEdgeBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: counterEdgeHeight - 1)
                    }
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 1,
                            bottomLeadingRadius: 3,
                            bottomTrailingRadius: 3,
                            topTrailingRadius: 1,
                            style: .continuous
                        )
                    )
                    .shadow(
                        color: .black.opacity(colorScheme == .dark ? 0.45 : 0.16),
                        radius: 4,
                        y: 2
                    )
                    .zIndex(2)

                    // Утопленная Gola-рейка под 6 подписей
                    ZStack(alignment: .top) {
                        golaRailColor
                        LinearGradient(
                            colors: [Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 6)
                    }
                    .frame(height: golaRailHeight)
                    .padding(.horizontal, 3)
                }

                // 6 строго равных колонок (по 16.67%): Мясо, Птица, Рыба | Супы | Завтраки, Гарниры
                HStack(alignment: .bottom, spacing: 0) {
                    counterCategoryButton(.mainMeat, label: "Мясо", useShelfAsset: false, maxWidth: 46, maxHeight: 46, shadowWidth: 32, bottomGapFraction: 0.195, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterCategoryButton(.mainPoultry, label: "Птица", useShelfAsset: false, maxWidth: 46, maxHeight: 46, shadowWidth: 34, bottomGapFraction: 0.193, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterCategoryButton(.mainFishSeafood, label: "Рыба", useShelfAsset: false, maxWidth: 46, maxHeight: 46, shadowWidth: 32, bottomGapFraction: 0.197, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterCategoryButton(.soups, label: "Супы", useShelfAsset: false, maxWidth: 44, maxHeight: 44, shadowWidth: 28, bottomGapFraction: 0.137, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterCategoryButton(.breakfast, label: "Завтрак", useShelfAsset: true, maxWidth: 48, maxHeight: 30, shadowWidth: 36, bottomGapFraction: 0, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterCategoryButton(.sidesSauces, label: "Гарниры", useShelfAsset: false, maxWidth: 46, maxHeight: 46, shadowWidth: 32, bottomGapFraction: 0.191, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                }
                .padding(.horizontal, 3)
                .zIndex(5)
            }

            // Нижний гарнитур: шкафчики с вентиляцией под грилем/плитой + встроенный холодильник под завтраком
            GeometryReader { geo in
                let outerPad: CGFloat = 6
                let gap: CGFloat = 6
                let innerWidth = geo.size.width - outerPad * 2
                let fridgeWidth = max(108, innerWidth * 0.355)
                let leftTotal = innerWidth - fridgeWidth - gap
                let grillDoorWidth = max(56, leftTotal * 0.62)
                let stoveDoorWidth = max(36, leftTotal - grillDoorWidth - gap)

                VStack(spacing: 0) {
                    HStack(spacing: gap) {
                        cabinetDoor(handleOnTrailing: true, showVents: true)
                            .frame(width: grillDoorWidth, height: 96)

                        cabinetDoor(handleOnTrailing: false, showVents: false)
                            .frame(width: stoveDoorWidth, height: 96)

                        builtInFridgeUnit
                            .frame(width: fridgeWidth, height: 96)
                    }
                    .padding(.horizontal, outerPad)
                    .padding(.top, 5)
                    .padding(.bottom, 6)

                    // Нижний цоколь
                    ZStack(alignment: .top) {
                        plinthColor
                        Rectangle()
                            .fill(Color.black.opacity(0.22))
                            .frame(height: 1.5)
                    }
                    .frame(height: 11)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(height: 118)
            .background(
                LinearGradient(
                    colors: [cabinetTop, cabinetBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 22,
                    bottomTrailingRadius: 22,
                    topTrailingRadius: 0,
                    style: .continuous
                )
            )
            .padding(.horizontal, 3)
        }
    }

    // MARK: - Flush Built-In Grill & Single Induction Burner

    private func builtInGrillZone(width: CGFloat) -> some View {
        let height: CGFloat = 24
        let isGrillActive = selected == .mainMeat || selected == .mainPoultry || selected == .mainFishSeafood

        return ZStack {
            CoolinarPerspectiveSurface(topInset: 4)
                .fill(Color.black.opacity(colorScheme == .dark ? 0.72 : 0.42))
                .frame(width: width + 2, height: height + 2)

            CoolinarPerspectiveSurface(topInset: 4)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.14, green: 0.125, blue: 0.12),
                            Color(red: 0.08, green: 0.075, blue: 0.075)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: width, height: height)
                .overlay {
                    // Тёплый жар углей под решёткой гриля
                    CoolinarPerspectiveSurface(topInset: 4)
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.42, blue: 0.18)
                                        .opacity(isGrillActive ? 0.62 : 0.24),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 2,
                                endRadius: width * 0.48
                            )
                        )
                }
                .overlay {
                    // Параллельные чугунные прутья решётки гриля
                    Canvas { context, size in
                        let bars = 12
                        var path = Path()
                        for i in 1..<bars {
                            let t = CGFloat(i) / CGFloat(bars)
                            let topX = 4 + (size.width - 8) * t
                            let botX = size.width * t
                            path.move(to: CGPoint(x: topX, y: 1))
                            path.addLine(to: CGPoint(x: botX, y: size.height - 1))
                        }
                        context.stroke(path, with: .color(Color.black.opacity(0.65)), lineWidth: 1.4)
                        context.stroke(path, with: .color(Color.white.opacity(0.14)), lineWidth: 0.5)
                    }
                    .clipShape(CoolinarPerspectiveSurface(topInset: 4))
                }
                .overlay {
                    CoolinarPerspectiveSurface(topInset: 4)
                        .stroke(
                            LinearGradient(
                                colors: [Color.black.opacity(0.60), Color.white.opacity(0.24)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.9
                        )
                }
        }
        .frame(width: width, height: height)
    }

    private func singleBurnerZone(width: CGFloat) -> some View {
        let height: CGFloat = 24
        let isSoupActive = selected == .soups

        return ZStack {
            CoolinarPerspectiveSurface(topInset: 2.5)
                .fill(Color.black.opacity(colorScheme == .dark ? 0.65 : 0.35))
                .frame(width: width + 2, height: height + 2)

            CoolinarPerspectiveSurface(topInset: 2.5)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.085, green: 0.090, blue: 0.102),
                            Color(red: 0.135, green: 0.142, blue: 0.158)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: width, height: height)
                .overlay {
                    ZStack {
                        if isSoupActive {
                            Ellipse()
                                .fill(Color(red: 1.0, green: 0.42, blue: 0.22).opacity(0.48))
                                .frame(width: width * 0.72, height: 13)
                                .blur(radius: 4)
                        }
                        Ellipse()
                            .stroke(
                                isSoupActive
                                    ? Color(red: 1.0, green: 0.48, blue: 0.26).opacity(0.95)
                                    : Color.white.opacity(0.24),
                                lineWidth: isSoupActive ? 1.4 : 0.9
                            )
                            .frame(width: width * 0.62, height: 10)
                    }
                    .padding(.bottom, 3)
                }
                .overlay(alignment: .bottom) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(isSoupActive ? Color(red: 1.0, green: 0.48, blue: 0.28) : Color.white.opacity(0.32))
                            .frame(width: 2.2, height: 2.2)
                        Circle()
                            .fill(Color.white.opacity(0.28))
                            .frame(width: 2.2, height: 2.2)
                    }
                    .padding(.bottom, 2)
                }
                .overlay {
                    CoolinarPerspectiveSurface(topInset: 2.5)
                        .stroke(Color.white.opacity(0.20), lineWidth: 0.8)
                }
        }
        .frame(width: width, height: height)
    }

    // MARK: - Built-In Glass-Door Mini-Fridge (Десерты)

    private var builtInFridgeUnit: some View {
        let isSelected = selected == .desserts
        let dessertsGlow = RecipeCategory.desserts.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = .desserts
            }
        } label: {
            ZStack {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(dessertsGlow.opacity(colorScheme == .dark ? 0.36 : 0.28))
                        .blur(radius: 8)
                }

                // Корпус встроенного холодильника заподлицо с гарнитуром
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.20, green: 0.21, blue: 0.23),
                                Color(red: 0.13, green: 0.14, blue: 0.155)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        ZStack {
                            // Охлаждённая стеклянная камера с мягкой LED-подсветкой сверху
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.78, green: 0.89, blue: 0.98)
                                                .opacity(isSelected ? 0.56 : 0.34),
                                            Color(red: 0.20, green: 0.27, blue: 0.34)
                                                .opacity(0.88),
                                            Color(red: 0.10, green: 0.14, blue: 0.18)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )

                            // Верхняя LED-полоса
                            VStack {
                                RoundedRectangle(cornerRadius: 1, style: .continuous)
                                    .fill(Color.white.opacity(isSelected ? 0.95 : 0.65))
                                    .frame(height: 2)
                                    .padding(.horizontal, 12)
                                    .padding(.top, 3)
                                Spacer()
                            }

                            // Стеклянная полка и чизкейк внутри
                            VStack(spacing: 0) {
                                Spacer(minLength: 10)
                                ZStack(alignment: .bottom) {
                                    Ellipse()
                                        .fill(Color.black.opacity(0.45))
                                        .frame(width: 50, height: 5)
                                        .blur(radius: 2)
                                        .offset(y: 1)

                                    Image(RecipeCategory.desserts.shelfSceneAssetName)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxWidth: 66, maxHeight: 42, alignment: .bottom)
                                        .scaleEffect(isSelected ? 1.08 : 1.0, anchor: .bottom)
                                        .offset(y: isSelected ? -3 : 0)
                                }
                                Rectangle()
                                    .fill(Color.white.opacity(0.42))
                                    .frame(height: 1.8)
                                    .padding(.horizontal, 4)
                                Spacer(minLength: 21)
                            }

                            // Диагональный блик стекла дверцы
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.16), .clear, .clear],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )

                            // Подпись в нижней рамке стекла
                            VStack {
                                Spacer()
                                Text("Десерты")
                                    .font(.system(size: 9, weight: isSelected ? .bold : .medium))
                                    .lineLimit(1)
                                    .padding(.horizontal, isSelected ? 7 : 4)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        isSelected ? sectionAccent.accent : Color.black.opacity(0.45),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(isSelected ? sectionAccent.foreground : Color.white.opacity(0.90))
                                    .padding(.bottom, 4)
                            }
                        }
                        .padding(.leading, 11)
                        .padding(.trailing, 7)
                        .padding(.vertical, 7)
                        .overlay(alignment: .leading) {
                            // Вертикальная металлическая ручка дверцы
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(white: 0.88), Color(white: 0.56)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: 3, height: 34)
                                .padding(.leading, 4.5)
                                .shadow(color: .black.opacity(0.55), radius: 1.5, x: 1)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(
                                isSelected ? sectionAccent.accent : Color.black.opacity(0.45),
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.55 : 0.18), radius: 3, y: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RecipeCategory.desserts.localizedTitle)
    }

    private func cabinetDoor(handleOnTrailing: Bool, showVents: Bool) -> some View {
        ZStack(alignment: handleOnTrailing ? .topTrailing : .topLeading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.03 : 0.36))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(cabinetBorder.opacity(0.62), lineWidth: 1)
                )

            if showVents {
                VStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule()
                            .fill(Color.black.opacity(colorScheme == .dark ? 0.45 : 0.12))
                            .frame(height: 1.8)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 11)
            } else {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.72), Color(white: 0.45)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 14, height: 3)
                    .padding(.top, 10)
                    .padding(.horizontal, 7)
            }
        }
    }

    // MARK: - Equal-Width Grounded Item Buttons

    private func shelfCategoryButton(
        _ category: RecipeCategory,
        label: String,
        useShelfAsset: Bool,
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        shadowWidth: CGFloat,
        bottomGapFraction: CGFloat,
        baseSpacer: CGFloat
    ) -> some View {
        let isSelected = selected == category
        let glow = category.adaptivePalette.glowColor
        let assetName = useShelfAsset ? category.shelfSceneAssetName : category.illustrationAssetName
        let baseDrop = bottomGapFraction * maxHeight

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
                                    .frame(width: maxWidth, height: max(26, maxHeight * 0.85))
                                    .blur(radius: 11)
                                    .opacity(colorScheme == .dark ? 0.56 : 0.44)
                                    .offset(y: -4)
                            }

                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.60) : (isSelected ? 0.18 : 0.34)))
                                .frame(width: isSelected ? shadowWidth * 0.90 : shadowWidth, height: 5)
                                .blur(radius: isSelected ? 3.5 : 2.2)
                                .offset(y: 1.5)

                            Image(assetName)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: .bottom)
                                .opacity(isSelected ? 1.0 : 0.96)
                                .scaleEffect(isSelected ? 1.10 : 1.0, anchor: .bottom)
                                .offset(y: baseDrop + (isSelected ? -4 : 0))
                        }
                    }

                Color.clear
                    .frame(height: baseSpacer)

                labelPill(label, isSelected: isSelected, height: shelfLabelHeight, fontSize: 9.5)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.localizedTitle)
    }

    private func counterCategoryButton(
        _ category: RecipeCategory,
        label: String,
        useShelfAsset: Bool,
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        shadowWidth: CGFloat,
        bottomGapFraction: CGFloat,
        baseSpacer: CGFloat,
        labelBottomPadding: CGFloat
    ) -> some View {
        let isSelected = selected == category
        let glow = category.adaptivePalette.glowColor
        let assetName = useShelfAsset ? category.shelfSceneAssetName : category.illustrationAssetName
        let baseDrop = bottomGapFraction * maxHeight

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = category
            }
        } label: {
            VStack(spacing: 0) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            if isSelected {
                                Ellipse()
                                    .fill(glow)
                                    .frame(width: maxWidth, height: max(26, maxHeight * 0.85))
                                    .blur(radius: 11)
                                    .opacity(colorScheme == .dark ? 0.56 : 0.44)
                                    .offset(y: -4)
                            }

                            Ellipse()
                                .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.36 : 0.62) : (isSelected ? 0.18 : 0.34)))
                                .frame(width: isSelected ? shadowWidth * 0.90 : shadowWidth, height: 5)
                                .blur(radius: isSelected ? 3.5 : 2.2)
                                .offset(y: 1.5)

                            Image(assetName)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: .bottom)
                                .opacity(isSelected ? 1.0 : 0.96)
                                .scaleEffect(isSelected ? 1.10 : 1.0, anchor: .bottom)
                                .offset(y: baseDrop + (isSelected ? -4 : 0))
                        }
                    }

                Color.clear
                    .frame(height: baseSpacer)

                labelPill(label, isSelected: isSelected, height: counterLabelHeight, fontSize: 9)
                    .padding(.bottom, labelBottomPadding)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.localizedTitle)
    }

    private func labelPill(_ label: String, isSelected: Bool, height: CGFloat, fontSize: CGFloat) -> some View {
        Text(label)
            .font(.system(size: fontSize, weight: isSelected ? .bold : .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.68)
            .padding(.horizontal, isSelected ? 5 : 1.5)
            .frame(height: height)
            .background(
                isSelected ? sectionAccent.accent : Color.clear,
                in: Capsule()
            )
            .foregroundStyle(isSelected ? sectionAccent.foreground : .secondary)
    }
}

// MARK: - Thick Sculptural Wavy Green Branch (holds Салаты & Веган)

private struct WavyGreenBranchView: View {
    let isDark: Bool

    var body: some View {
        Canvas { context, size in
            let startX: CGFloat = 10
            let endX = size.width - 8
            let midY = size.height * 0.56

            func branchPath(yOffset: CGFloat = 0) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: startX, y: midY + 1 + yOffset))
                p.addCurve(
                    to: CGPoint(x: startX + (endX - startX) * 0.50, y: midY + 1.5 + yOffset),
                    control1: CGPoint(x: startX + (endX - startX) * 0.18, y: midY - 6.5 + yOffset),
                    control2: CGPoint(x: startX + (endX - startX) * 0.34, y: midY + 7.5 + yOffset)
                )
                p.addCurve(
                    to: CGPoint(x: endX, y: midY - 0.5 + yOffset),
                    control1: CGPoint(x: startX + (endX - startX) * 0.68, y: midY - 6 + yOffset),
                    control2: CGPoint(x: startX + (endX - startX) * 0.86, y: midY + 5.5 + yOffset)
                )
                return p
            }

            // Мягкая падающая тень от толстой ветки на стену
            context.stroke(
                branchPath(yOffset: 4.5),
                with: .color(Color.black.opacity(isDark ? 0.46 : 0.18)),
                style: StrokeStyle(lineWidth: 16, lineCap: .round)
            )

            // Толстая ветка (примерно как дубовая полка по массе — 16pt) с объёмным градиентом
            let branchGradient = GraphicsContext.Shading.linearGradient(
                Gradient(
                    colors: isDark
                        ? [
                            Color(red: 0.44, green: 0.63, blue: 0.36),
                            Color(red: 0.28, green: 0.46, blue: 0.24),
                            Color(red: 0.16, green: 0.29, blue: 0.15)
                        ]
                        : [
                            Color(red: 0.48, green: 0.68, blue: 0.37),
                            Color(red: 0.32, green: 0.53, blue: 0.26),
                            Color(red: 0.20, green: 0.36, blue: 0.17)
                        ]
                ),
                startPoint: CGPoint(x: 0, y: midY - 10),
                endPoint: CGPoint(x: 0, y: midY + 11)
            )
            context.stroke(
                branchPath(),
                with: branchGradient,
                style: StrokeStyle(lineWidth: 16, lineCap: .round)
            )

            // Деликатный верхний блик, задающий объёмную поверхность ветки
            context.stroke(
                branchPath(yOffset: -4.2),
                with: .color(Color.white.opacity(isDark ? 0.16 : 0.28)),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
            )

            // Пышные минималистичные листики по изгибам и кончикам ветки
            let leaves: [(t: CGFloat, dy: CGFloat, angle: Double, len: CGFloat, shade: Int)] = [
                (0.02, -5, -2.55, 11, 1),
                (0.04, 6, 2.35, 10, 2),
                (0.16, 8, 1.05, 10, 0),
                (0.28, -7, -0.75, 11, 1),
                (0.42, 9, 0.85, 11.5, 2),
                (0.56, -7, -0.80, 10.5, 0),
                (0.71, 8, 0.90, 10.5, 1),
                (0.84, -7, -0.72, 10, 2),
                (0.97, -5, -0.35, 11.5, 1),
                (0.98, 5, 0.45, 10, 0)
            ]

            let palette: [Color] = isDark
                ? [
                    Color(red: 0.36, green: 0.58, blue: 0.32),
                    Color(red: 0.48, green: 0.70, blue: 0.40),
                    Color(red: 0.24, green: 0.42, blue: 0.22)
                ]
                : [
                    Color(red: 0.34, green: 0.58, blue: 0.29),
                    Color(red: 0.48, green: 0.72, blue: 0.37),
                    Color(red: 0.23, green: 0.44, blue: 0.22)
                ]

            for leaf in leaves {
                let pt = CGPoint(x: startX + (endX - startX) * leaf.t, y: midY + leaf.dy)
                var leafPath = Path()
                leafPath.move(to: .zero)
                leafPath.addQuadCurve(to: CGPoint(x: leaf.len, y: 0), control: CGPoint(x: leaf.len * 0.45, y: -leaf.len * 0.48))
                leafPath.addQuadCurve(to: .zero, control: CGPoint(x: leaf.len * 0.45, y: leaf.len * 0.48))
                leafPath.closeSubpath()

                var transform = CGAffineTransform(translationX: pt.x, y: pt.y)
                transform = transform.rotated(by: leaf.angle)
                context.fill(leafPath.applying(transform), with: .color(palette[leaf.shade]))
            }
        }
    }
}

// MARK: - Shelf-Mounted Г-Shaped Brushed-Steel Faucet (rises from right edge of shelf)

private struct ShelfMountedFaucetView: View {
    let isActive: Bool

    var body: some View {
        Canvas { context, size in
            let baseX = size.width * 0.81
            let spoutX = size.width * 0.5 - 10
            let baseY = size.height - 2
            let topY: CGFloat = 7
            let radius: CGFloat = 10

            let metal = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Color(white: 0.88), Color(white: 0.54), Color(white: 0.76)]),
                startPoint: CGPoint(x: spoutX, y: topY),
                endPoint: CGPoint(x: baseX + 6, y: baseY)
            )

            // Основание-фланец на поверхности полки справа
            let collar = Path(roundedRect: CGRect(x: baseX - 6.5, y: baseY - 5, width: 13, height: 6), cornerRadius: 2)
            context.fill(collar, with: metal)
            context.stroke(collar, with: .color(.black.opacity(0.28)), lineWidth: 0.6)

            // Труба крана буквой «Г»: вверх от полки → скруглённый угол → влево над стаканом → короткий носик вниз
            var pipe = Path()
            pipe.move(to: CGPoint(x: baseX, y: baseY - 4))
            pipe.addLine(to: CGPoint(x: baseX, y: topY + radius))
            pipe.addQuadCurve(
                to: CGPoint(x: baseX - radius, y: topY),
                control: CGPoint(x: baseX, y: topY)
            )
            pipe.addLine(to: CGPoint(x: spoutX + 5, y: topY))
            pipe.addQuadCurve(
                to: CGPoint(x: spoutX, y: topY + 6),
                control: CGPoint(x: spoutX, y: topY)
            )
            pipe.addLine(to: CGPoint(x: spoutX, y: topY + 11))

            // Тень от трубы для объёма
            var shadowPipe = pipe
            shadowPipe = shadowPipe.applying(CGAffineTransform(translationX: 1.5, y: 1.5))
            context.stroke(shadowPipe, with: .color(.black.opacity(0.18)), style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round))

            context.stroke(pipe, with: metal, style: StrokeStyle(lineWidth: 5.0, lineCap: .round, lineJoin: .round))

            // Тонкий верхний блик
            context.stroke(pipe, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))

            // Компактный рычажок смешивания справа у основания
            var lever = Path()
            lever.move(to: CGPoint(x: baseX + 2.5, y: baseY - 11))
            lever.addLine(to: CGPoint(x: baseX + 12, y: baseY - 16))
            context.stroke(lever, with: metal, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))

            // Лёгкая струйка воды прямо в стакан при выборе «Напитки»
            if isActive {
                var stream = Path()
                stream.move(to: CGPoint(x: spoutX, y: topY + 13))
                stream.addLine(to: CGPoint(x: spoutX, y: topY + 23))
                context.stroke(
                    stream,
                    with: .color(Color(red: 0.50, green: 0.80, blue: 0.98).opacity(0.88)),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                )
            }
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
