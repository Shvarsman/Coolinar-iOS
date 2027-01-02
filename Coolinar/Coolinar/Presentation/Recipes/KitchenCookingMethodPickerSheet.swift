import SwiftUI

/// Интерактивный выбор способа готовки на скандинавской кухне с 3D-миниатюрами:
/// верхняя дубовая полка в перспективе (СВЧ, пароварка, тушение, гриль, блендер),
/// каменная столешница со встроенной чёрной индукционной панелью
/// (аэрогриль, варка, жарка, мультиварка) и нижний гарнитур со встроенной духовкой.
struct KitchenCookingMethodPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.coolinarAccent) private var sectionAccent
    @Binding var selected: CookingMethod?

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Что используем для готовки?")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("Нажмите на нужный прибор на кухне или выберите «Без готовки».")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                KitchenFlatScene(selected: $selected)
                    .padding(.horizontal)

                HStack(spacing: 10) {
                    Button {
                        withAnimation(.snappy) {
                            selected = (selected == .noCook) ? nil : .noCook
                        }
                    } label: {
                        HStack(spacing: 8) {
                            KitchenApplianceIllustration(
                                method: .noCook,
                                isAccent: selected == .noCook,
                                size: 24,
                                showShadow: false
                            )
                            Text("Без готовки")
                                .font(.subheadline.weight(selected == .noCook ? .semibold : .medium))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            selected == .noCook
                                ? sectionAccent.accent
                                : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(selected == .noCook ? sectionAccent.foreground : .primary)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if let selected {
                        HStack(spacing: 6) {
                            CoolinarIconView(icon: .checkmarkCircle, size: CoolinarIconSize.control)
                                .foregroundStyle(sectionAccent.accent)
                            Text(selected.localizedTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    } else {
                        Text("Не выбран")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal)
                .animation(.snappy, value: selected)

                Spacer(minLength: 4)

                Button {
                    dismiss()
                } label: {
                    Text(selected == nil ? "Оставить без способа" : "Готово")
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
                if selected != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Сбросить") {
                            withAnimation(.snappy) { selected = nil }
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Perspective Surface Shape

/// Трапеция для отображения горизонтальных поверхностей (полка, столешница, стол) в 3/4-перспективе.
struct CoolinarPerspectiveSurface: Shape {
    var topInset: CGFloat

    func path(in rect: CGRect) -> Path {
        let inset = min(topInset, rect.width * 0.2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Scandinavian Kitchen Scene

private struct KitchenFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: CookingMethod?

    private let wallTop = Color(
        light: Color(red: 0.965, green: 0.960, blue: 0.950),
        dark: Color(red: 0.128, green: 0.128, blue: 0.125)
    )
    private let wallBottom = Color(
        light: Color(red: 0.916, green: 0.910, blue: 0.896),
        dark: Color(red: 0.092, green: 0.092, blue: 0.090)
    )
    private let tileLine = Color(
        light: Color.black.opacity(0.045),
        dark: Color.white.opacity(0.045)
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

    // Геометрия ярусов под фронтальный ракурс (единая система координат: подписи строго ПОД передней кромкой)
    private let shelfTopHeight: CGFloat = 16
    private let shelfEdgeHeight: CGFloat = 9
    private let shelfLabelHeight: CGFloat = 18
    private let shelfLabelGap: CGFloat = 4

    private let counterTopHeight: CGFloat = 36
    private let counterEdgeHeight: CGFloat = 11
    private let golaRailHeight: CGFloat = 22
    private let counterLabelHeight: CGFloat = 18

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя дубовая полка в перспективе (приборы стоят прямо на дереве)
            upperShelfSection
                .padding(.horizontal, 12)
                .padding(.top, 22)

            Spacer(minLength: 24)

            // 2. Столешница + встроенная чёрная индукция + нижний гарнитур со встроенной духовкой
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
                // Скандинавский плиточный фартук
                Canvas { context, size in
                    let stepX: CGFloat = 28
                    let stepY: CGFloat = 26
                    var path = Path()
                    var x: CGFloat = stepX
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: size.height * 0.20))
                        path.addLine(to: CGPoint(x: x, y: size.height * 0.68))
                        x += stepX
                    }
                    var y: CGFloat = size.height * 0.24
                    while y < size.height * 0.68 {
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

    // MARK: - Tier 1: Upper Oak Wall Shelf

    private var upperShelfSection: some View {
        let labelBand = shelfLabelHeight + shelfLabelGap
        // Опорная точка приборов внутри плоскости полки (6pt от передней кромки, 10pt до стены)
        let baseSpacer = shelfEdgeHeight + labelBand + 6 - shelfLabelHeight

        return ZStack(alignment: .bottom) {
            // Фоновый слой: 3D-полка с глубиной, кромкой и тенью на стене
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    CoolinarPerspectiveSurface(topInset: 10)
                        .fill(
                            LinearGradient(
                                colors: [oakTopBack, oakTopFront],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: shelfTopHeight)

                    // Мягкая тень в стыке со стеной (ambient occlusion)
                    CoolinarPerspectiveSurface(topInset: 10)
                        .fill(
                            LinearGradient(
                                colors: [Color.black.opacity(colorScheme == .dark ? 0.36 : 0.16), .clear],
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

            // Передний слой: 5 фронтальных приборов с точным выравниванием по дубовой поверхности
            HStack(alignment: .bottom, spacing: 2) {
                shelfApplianceButton(.microwave, label: "СВЧ", maxWidth: 60, maxHeight: 42, shadowWidth: 52, baseSpacer: baseSpacer)
                shelfApplianceButton(.steaming, label: "Пароварка", maxWidth: 58, maxHeight: 48, shadowWidth: 44, baseSpacer: baseSpacer)
                shelfApplianceButton(.stewing, label: "Тушение", maxWidth: 58, maxHeight: 36, shadowWidth: 44, baseSpacer: baseSpacer)
                shelfApplianceButton(.grill, label: "Гриль", maxWidth: 58, maxHeight: 42, shadowWidth: 48, baseSpacer: baseSpacer)
                shelfApplianceButton(.blender, label: "Блендер", maxWidth: 52, maxHeight: 62, shadowWidth: 28, baseSpacer: baseSpacer)
            }
            .padding(.horizontal, 10)
        }
    }

    // MARK: - Tier 2 + 3: Countertop + Flush Induction + Built-In Oven Cabinetry

    private var lowerKitchenUnit: some View {
        // Опорная точка приборов: ~10pt выше переднего края каменной столешницы,
        // прямо на плоскости конфорок индукционной панели.
        let baseLiftFromBottom = golaRailHeight + counterEdgeHeight + 10
        let labelBottomPadding = (golaRailHeight - counterLabelHeight) / 2
        let baseSpacer = baseLiftFromBottom - (labelBottomPadding + counterLabelHeight)

        return VStack(spacing: 0) {
            // Столешница + встроенная панель + Gola-профиль с подписями
            ZStack(alignment: .bottom) {
                // Архитектурный слой столешницы
                VStack(spacing: 0) {
                    ZStack(alignment: .bottom) {
                        // Каменная плоскость в лёгкой перспективе под фронтальный ракурс
                        CoolinarPerspectiveSurface(topInset: 10)
                            .fill(
                                LinearGradient(
                                    colors: [stoneBack, stoneFront],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: counterTopHeight)

                        // Тень в стыке столешницы с фартуком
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

                        // Встроенная заподлицо чёрная стеклянная индукционная панель (ровно 50% ширины — над духовкой!)
                        GeometryReader { geo in
                            let cooktopWidth = geo.size.width * 0.50
                            inductionCooktop(width: cooktopWidth)
                                .position(x: geo.size.width / 2, y: counterTopHeight / 2 + 1)
                        }
                        .frame(height: counterTopHeight)
                    }
                    .frame(height: counterTopHeight)

                    // Передний свес каменной столешницы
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

                    // Утопленная Gola-рейка между столешницей и фасадами (чистое место под подписи)
                    ZStack(alignment: .top) {
                        golaRailColor
                        LinearGradient(
                            colors: [Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 7)
                    }
                    .frame(height: golaRailHeight)
                    .padding(.horizontal, 3)
                }

                // Интерактивный слой: 4 строго равные колонки (25% каждая) над столешницей и конфорками
                HStack(alignment: .bottom, spacing: 0) {
                    counterApplianceButton(.airFryer, label: "Аэрогриль", maxWidth: 56, maxHeight: 60, shadowWidth: 42, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterApplianceButton(.stovetop, label: "Варка", maxWidth: 62, maxHeight: 54, shadowWidth: 48, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                    counterApplianceButton(.frying, label: "Жарка", maxWidth: 92, maxHeight: 38, shadowWidth: 50, fixedWidth: 92, xOffset: 11, shadowXOffset: -4, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                        .zIndex(2)
                    counterApplianceButton(.slowCooker, label: "Мультиварка", maxWidth: 56, maxHeight: 54, shadowWidth: 44, baseSpacer: baseSpacer, labelBottomPadding: labelBottomPadding)
                }
                .padding(.horizontal, 3)
                .zIndex(5)
            }

            // Нижний гарнитур вплотную под Gola-рейкой: две дверцы + встроенный духовой шкаф
            GeometryReader { geo in
                let gap: CGFloat = 6
                let outerPad: CGFloat = 6
                let innerWidth = geo.size.width - outerPad * 2
                let ovenWidth = innerWidth * 0.50
                let sideWidth = max(44, (innerWidth - ovenWidth - gap * 2) / 2)

                VStack(spacing: 0) {
                    HStack(spacing: gap) {
                        cabinetDoor(handleOnTrailing: true)
                            .frame(width: sideWidth, height: 112)

                        builtInOvenUnit
                            .frame(width: ovenWidth, height: 112)

                        cabinetDoor(handleOnTrailing: false)
                            .frame(width: sideWidth, height: 112)
                    }
                    .padding(.horizontal, outerPad)
                    .padding(.top, 5)
                    .padding(.bottom, 6)

                    // Нижний цоколь гарнитура
                    ZStack(alignment: .top) {
                        plinthColor
                        Rectangle()
                            .fill(Color.black.opacity(0.22))
                            .frame(height: 1.5)
                    }
                    .frame(height: 12)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(height: 135)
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

    // MARK: - Flush Embedded Black-Glass Induction Cooktop

    private func inductionCooktop(width: CGFloat) -> some View {
        let height: CGFloat = 26
        let stovetopActive = selected == .stovetop
        let fryingActive = selected == .frying

        return ZStack {
            // Заглубление/фаска посадочного места в камне
            CoolinarPerspectiveSurface(topInset: 5)
                .fill(Color.black.opacity(colorScheme == .dark ? 0.65 : 0.35))
                .frame(width: width + 2, height: height + 2)

            // Чёрная глянцевая стеклокерамика заподлицо со столешницей
            CoolinarPerspectiveSurface(topInset: 5)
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
                    // Лёгкий диагональный блик стекла
                    CoolinarPerspectiveSurface(topInset: 5)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.09), .clear, Color.white.opacity(0.04)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    // Две перспективные конфорки ровно под кастрюлей и сковородой
                    HStack(spacing: 0) {
                        burnerZone(isActive: stovetopActive, width: width * 0.36)
                            .frame(maxWidth: .infinity)
                        burnerZone(isActive: fryingActive, width: width * 0.38)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 4)
                }
                .overlay(alignment: .bottom) {
                    // Минималистичная сенсорная панель на переднем крае стекла
                    HStack(spacing: 5) {
                        ForEach(0..<4, id: \.self) { index in
                            Circle()
                                .fill(
                                    (index == 1 && stovetopActive) || (index == 2 && fryingActive)
                                        ? Color(red: 1.0, green: 0.48, blue: 0.28)
                                        : Color.white.opacity(0.32)
                                )
                                .frame(width: 2.5, height: 2.5)
                        }
                    }
                    .padding(.bottom, 2.5)
                }
                .overlay {
                    // Тонкая металлическая фаска заподлицо со столешницей
                    CoolinarPerspectiveSurface(topInset: 5)
                        .stroke(
                            LinearGradient(
                                colors: [Color.black.opacity(0.55), Color.white.opacity(0.24)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.9
                        )
                }
        }
        .frame(width: width, height: height)
    }

    private func burnerZone(isActive: Bool, width: CGFloat) -> some View {
        ZStack {
            if isActive {
                Ellipse()
                    .fill(Color(red: 1.0, green: 0.40, blue: 0.20).opacity(0.45))
                    .frame(width: width * 1.15, height: 16)
                    .blur(radius: 4.5)
            }
            Ellipse()
                .stroke(
                    isActive
                        ? Color(red: 1.0, green: 0.48, blue: 0.26).opacity(0.95)
                        : Color.white.opacity(0.22),
                    lineWidth: isActive ? 1.5 : 0.9
                )
                .frame(width: width, height: 11)
        }
    }

    // MARK: - Truly Built-In Matte-Charcoal Oven

    private var builtInOvenUnit: some View {
        let isSelected = selected == .oven
        let ovenGlow = CookingMethod.oven.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = isSelected ? nil : .oven
            }
        } label: {
            ZStack {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(ovenGlow.opacity(colorScheme == .dark ? 0.35 : 0.28))
                        .blur(radius: 8)
                }

                // Ниша-вырез в фасаде гарнитура
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.165, green: 0.172, blue: 0.184),
                                Color(red: 0.115, green: 0.120, blue: 0.130)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        VStack(spacing: 4) {
                            // Верхняя панель управления с 2 металлическими регуляторами и дисплеем
                            HStack(spacing: 0) {
                                ovenKnob
                                Spacer()
                                ZStack {
                                    Capsule()
                                        .fill(Color.black.opacity(0.55))
                                        .frame(width: 40, height: 11)
                                    Text(isSelected ? "180°" : "• • •")
                                        .font(.system(size: isSelected ? 7.5 : 6, weight: .bold, design: .monospaced))
                                        .foregroundStyle(
                                            isSelected
                                                ? Color(red: 1.0, green: 0.76, blue: 0.42)
                                                : Color.white.opacity(0.32)
                                        )
                                }
                                Spacer()
                                ovenKnob
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 22)
                            .background(Color.white.opacity(0.03))
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(Color.black.opacity(0.60))
                                    .frame(height: 1)
                            }

                            // Ручка дверцы + тонированное стекло с тёплой подсветкой и решётками
                            VStack(spacing: 5) {
                                RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color(white: 0.86),
                                                Color(white: 0.62),
                                                Color(white: 0.76)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(height: 4.5)
                                    .padding(.horizontal, 14)
                                    .shadow(color: .black.opacity(0.65), radius: 2, y: 2)

                                ZStack {
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(Color(red: 0.06, green: 0.055, blue: 0.052))

                                    // Тёплый внутренний свет духовки
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(
                                            RadialGradient(
                                                colors: [
                                                    Color(red: 1.0, green: 0.66, blue: 0.28)
                                                        .opacity(isSelected ? 0.85 : 0.30),
                                                    Color(red: 0.72, green: 0.36, blue: 0.12)
                                                        .opacity(isSelected ? 0.45 : 0.12),
                                                    .clear
                                                ],
                                                center: UnitPoint(x: 0.5, y: 0.22),
                                                startRadius: 2,
                                                endRadius: 56
                                            )
                                        )

                                    // Две металлические решётки внутри камеры
                                    VStack(spacing: 11) {
                                        wireRack
                                        wireRack
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.top, 8)

                                    // Диагональный блик на стекле
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.11), .clear, .clear],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )

                                    // Подпись внутри нижней полосы дверцы (не закрывает стекло)
                                    VStack {
                                        Spacer()
                                        Text("Духовка")
                                            .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                                            .lineLimit(1)
                                            .padding(.horizontal, isSelected ? 7 : 3)
                                            .padding(.vertical, 1.5)
                                            .background(
                                                isSelected ? sectionAccent.accent : Color.black.opacity(0.45),
                                                in: Capsule()
                                            )
                                            .foregroundStyle(isSelected ? sectionAccent.foreground : Color.white.opacity(0.88))
                                            .padding(.bottom, 4)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.bottom, 8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                                        .padding(.horizontal, 10)
                                        .padding(.bottom, 8)
                                )
                            }
                            .frame(maxHeight: .infinity)
                        }
                    )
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
        .accessibilityLabel(CookingMethod.oven.localizedTitle)
    }

    private var ovenKnob: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.88), Color(white: 0.50)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 11, height: 11)
                .shadow(color: .black.opacity(0.55), radius: 1.5, y: 1)
            Circle()
                .fill(Color.black.opacity(0.55))
                .frame(width: 1.6, height: 1.6)
                .offset(y: -2.8)
        }
    }

    private var wireRack: some View {
        ZStack {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.65), Color.white.opacity(0.28)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 1.3)
        }
    }

    private func cabinetDoor(handleOnTrailing: Bool) -> some View {
        ZStack(alignment: handleOnTrailing ? .topTrailing : .topLeading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.03 : 0.36))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(cabinetBorder.opacity(0.62), lineWidth: 1)
                )

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.72), Color(white: 0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 18, height: 3.2)
                .padding(.top, 11)
                .padding(.horizontal, 9)
        }
    }

    // MARK: - Grounded Front-Elevation Appliance Buttons

    private func shelfApplianceButton(
        _ method: CookingMethod,
        label: String,
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        shadowWidth: CGFloat,
        baseSpacer: CGFloat
    ) -> some View {
        let isSelected = selected == method
        let glow = method.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = isSelected ? nil : method
            }
        } label: {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    if isSelected {
                        Ellipse()
                            .fill(glow)
                            .frame(width: maxWidth, height: maxHeight * 0.9)
                            .blur(radius: 12)
                            .opacity(colorScheme == .dark ? 0.55 : 0.42)
                            .offset(y: -4)
                    }

                    // Тонкая контактная тень строго под ровным дном прибора
                    contactShadow(width: shadowWidth, height: 5.5, isSelected: isSelected)
                        .offset(y: 2)

                    Image(method.kitchenSceneAssetName)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: .bottom)
                        .opacity(isSelected ? 1.0 : 0.96)
                        .scaleEffect(isSelected ? 1.08 : 1.0, anchor: .bottom)
                        .offset(y: isSelected ? -4 : 0)
                }
                .frame(height: maxHeight + 2, alignment: .bottom)

                // Прозрачный зазор над передней кромкой полки (текст НИКОГДА не лежит под ногами прибора)
                Color.clear
                    .frame(height: baseSpacer)

                labelPill(label, isSelected: isSelected, height: shelfLabelHeight)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(method.localizedTitle)
    }

    private func counterApplianceButton(
        _ method: CookingMethod,
        label: String,
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        shadowWidth: CGFloat,
        fixedWidth: CGFloat? = nil,
        xOffset: CGFloat = 0,
        shadowXOffset: CGFloat = 0,
        baseSpacer: CGFloat,
        labelBottomPadding: CGFloat
    ) -> some View {
        let isSelected = selected == method
        let glow = method.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = isSelected ? nil : method
            }
        } label: {
            VStack(spacing: 0) {
                // Опорный слот не зависит от ширины overlay — все 4 колонки HStack остаются ровно по 25%
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: maxHeight + 2)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            if isSelected {
                                Ellipse()
                                    .fill(glow)
                                    .frame(width: fixedWidth ?? maxWidth, height: max(28, maxHeight * 0.9))
                                    .blur(radius: 12)
                                    .opacity(colorScheme == .dark ? 0.55 : 0.42)
                                    .offset(x: shadowXOffset, y: -4)
                            }

                            contactShadow(width: shadowWidth, height: 6, isSelected: isSelected)
                                .offset(x: shadowXOffset, y: 2)

                            if let fixedWidth {
                                Image(method.kitchenSceneAssetName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: fixedWidth, height: maxHeight, alignment: .bottom)
                                    .opacity(isSelected ? 1.0 : 0.96)
                                    .scaleEffect(isSelected ? 1.08 : 1.0, anchor: .bottom)
                                    .offset(x: xOffset, y: isSelected ? -4 : 0)
                            } else {
                                Image(method.kitchenSceneAssetName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: .bottom)
                                    .opacity(isSelected ? 1.0 : 0.96)
                                    .scaleEffect(isSelected ? 1.08 : 1.0, anchor: .bottom)
                                    .offset(x: xOffset, y: isSelected ? -4 : 0)
                            }
                        }
                    }

                Color.clear
                    .frame(height: baseSpacer)

                labelPill(label, isSelected: isSelected, height: counterLabelHeight)
                    .padding(.bottom, labelBottomPadding)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(method.localizedTitle)
    }

    private func contactShadow(width: CGFloat, height: CGFloat, isSelected: Bool) -> some View {
        Ellipse()
            .fill(Color.black.opacity(colorScheme == .dark ? (isSelected ? 0.42 : 0.62) : (isSelected ? 0.20 : 0.36)))
            .frame(width: isSelected ? width * 0.90 : width, height: height)
            .blur(radius: isSelected ? 3.5 : 2.2)
    }

    private func labelPill(_ label: String, isSelected: Bool, height: CGFloat) -> some View {
        Text(label)
            .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .padding(.horizontal, isSelected ? 6 : 2)
            .frame(height: height)
            .background(
                isSelected ? sectionAccent.accent : Color.clear,
                in: Capsule()
            )
            .foregroundStyle(isSelected ? sectionAccent.foreground : .secondary)
    }
}

// MARK: - 3D Editorial Kitchen Appliance Miniatures

struct KitchenApplianceIllustration: View {
    let method: CookingMethod
    let isAccent: Bool
    var size: CGFloat = 68
    var showShadow: Bool = true

    init(method: CookingMethod, isAccent: Bool = true, size: CGFloat = 68, showShadow: Bool = true) {
        self.method = method
        self.isAccent = isAccent
        self.size = size
        self.showShadow = showShadow
    }

    var body: some View {
        Image(method.illustrationAssetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .opacity(isAccent ? 1.0 : 0.94)
            .shadow(
                color: showShadow ? .black.opacity(isAccent ? 0.22 : 0.12) : .clear,
                radius: showShadow ? max(2, size * 0.08) : 0,
                y: showShadow ? max(1, size * 0.04) : 0
            )
    }
}
