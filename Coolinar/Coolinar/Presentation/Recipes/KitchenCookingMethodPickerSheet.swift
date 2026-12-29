import SwiftUI

/// Интерактивный выбор способа готовки на минималистичной flat-кухне:
/// верхняя полка (микроволновка, пароварка, сотейник, гриль),
/// столешница и плита (аэрогриль, сковородка, кастрюля, мультиварка)
/// и нижний шкаф с духовкой под плитой.
struct KitchenCookingMethodPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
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
                        CoolinarLabel("Без готовки", icon: .leaf, size: CoolinarIconSize.control)
                            .font(.subheadline.weight(selected == .noCook ? .semibold : .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                selected == .noCook
                                    ? CoolinarTheme.accent
                                    : Color(uiColor: .secondarySystemGroupedBackground),
                                in: Capsule()
                            )
                            .foregroundStyle(selected == .noCook ? CoolinarTheme.accentForeground : .primary)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if let selected {
                        HStack(spacing: 6) {
                            CoolinarIconView(icon: .checkmarkCircle, size: CoolinarIconSize.control)
                                .foregroundStyle(CoolinarTheme.positive)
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

// MARK: - Flat Kitchen Illustration

private struct KitchenFlatScene: View {
    @Binding var selected: CookingMethod?

    private let wallColor = Color(
        light: Color(red: 0.945, green: 0.953, blue: 0.941),
        dark: Color(red: 0.118, green: 0.125, blue: 0.118)
    )
    private let shelfColor = Color(
        light: Color(red: 0.855, green: 0.867, blue: 0.847),
        dark: Color(red: 0.220, green: 0.231, blue: 0.216)
    )
    private let cabinetColor = Color(
        light: Color(red: 0.906, green: 0.914, blue: 0.898),
        dark: Color(red: 0.165, green: 0.173, blue: 0.161)
    )
    private let cabinetBorder = Color(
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
            // 1. Верхняя полка с приборами
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 6) {
                    applianceButton(.microwave, label: "СВЧ") {
                        microwaveIcon(isSelected: selected == .microwave)
                    }

                    applianceButton(.steaming, label: "Пароварка") {
                        steamerIcon(isSelected: selected == .steaming)
                    }

                    applianceButton(.stewing, label: "Тушение") {
                        dutchOvenIcon(isSelected: selected == .stewing)
                    }

                    applianceButton(.grill, label: "Гриль") {
                        grillIcon(isSelected: selected == .grill)
                    }

                    applianceButton(.blender, label: "Блендер") {
                        blenderIcon(isSelected: selected == .blender)
                    }
                }
                .padding(.horizontal, 10)

                // Полка
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(shelfColor)
                    .frame(height: 8)
                    .padding(.horizontal, 12)
            }
            .padding(.top, 24)

            Spacer(minLength: 26)

            // 2. Столешница: Аэрогриль | Плита (Сковородка + Кастрюля) | Мультиварка
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 10) {
                    // Аэрогриль слева
                    applianceButton(.airFryer, label: "Аэрогриль") {
                        airFryerIcon(isSelected: selected == .airFryer)
                    }
                    .frame(width: 68)

                    // Плита с двумя конфорками (Сковородка + Кастрюля)
                    VStack(spacing: 0) {
                        HStack(alignment: .bottom, spacing: 10) {
                            applianceButton(.frying, label: "Жарка") {
                                fryingPanIcon(isSelected: selected == .frying)
                            }

                            applianceButton(.stovetop, label: "Варка") {
                                potIcon(isSelected: selected == .stovetop)
                            }
                        }

                        // Варочная панель
                        ZStack {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(darkBody)
                                .frame(height: 8)
                            HStack(spacing: 36) {
                                Circle()
                                    .fill(selected == .frying ? CoolinarTheme.warning : Color.white.opacity(0.25))
                                    .frame(width: 4, height: 4)
                                Circle()
                                    .fill(selected == .stovetop ? CoolinarTheme.accent : Color.white.opacity(0.25))
                                    .frame(width: 4, height: 4)
                            }
                        }
                        .frame(width: 146)
                    }

                    // Мультиварка справа
                    applianceButton(.slowCooker, label: "Мультиварка") {
                        multicookerIcon(isSelected: selected == .slowCooker)
                    }
                    .frame(width: 68)
                }
                .padding(.horizontal, 10)

                // Столешница
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(shelfColor)
                    .frame(height: 9)
                    .padding(.horizontal, 8)
            }

            // 3. Нижние шкафы и духовка под плитой
            HStack(spacing: 8) {
                // Левый декоративный шкаф
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(cabinetColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(cabinetBorder, lineWidth: 1.5)
                    )
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(cabinetBorder)
                            .frame(width: 26, height: 4)
                            .padding(.top, 12)
                    }
                    .frame(width: 68, height: 112)

                // Духовка по центру под плитой
                Button {
                    toggle(.oven)
                } label: {
                    ovenCabinet(isSelected: selected == .oven)
                }
                .buttonStyle(.plain)

                // Правый декоративный шкаф
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(cabinetColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(cabinetBorder, lineWidth: 1.5)
                    )
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(cabinetBorder)
                            .frame(width: 26, height: 4)
                            .padding(.top, 12)
                    }
                    .frame(width: 68, height: 112)
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .background(
            wallColor,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(cabinetBorder.opacity(0.6), lineWidth: 1)
        )
    }

    private func toggle(_ method: CookingMethod) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            selected = (selected == method) ? nil : method
        }
    }

    private func applianceButton<Content: View>(
        _ method: CookingMethod,
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isSelected = selected == method
        let isDimmed = selected != nil && !isSelected

        return Button {
            toggle(method)
        } label: {
            VStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? CoolinarTheme.accent : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? CoolinarTheme.accent.opacity(0.14) : Color.clear,
                        in: Capsule()
                    )

                content()
            }
            .scaleEffect(isSelected ? 1.07 : 1.0, anchor: .bottom)
            .opacity(isDimmed ? 0.52 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(method.localizedTitle)
    }

    // MARK: - Flat Appliance Vector Shapes

    private func microwaveIcon(isSelected: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? CoolinarTheme.accent : darkBody)
                .frame(width: 68, height: 42)

            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.black.opacity(0.35))
                    .frame(width: 40, height: 28)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )

                VStack(spacing: 4) {
                    Circle().fill(Color.white.opacity(0.85)).frame(width: 5, height: 5)
                    Circle().fill(Color.white.opacity(0.85)).frame(width: 5, height: 5)
                    RoundedRectangle(cornerRadius: 2).fill(CoolinarTheme.warning).frame(width: 7, height: 3.5)
                }
            }
        }
    }

    private func steamerIcon(isSelected: Bool) -> some View {
        VStack(spacing: 1) {
            Capsule()
                .fill(midBody)
                .frame(width: 12, height: 4)
            RoundedRectangle(cornerRadius: 3)
                .fill(isSelected ? CoolinarTheme.accent : midBody)
                .frame(width: 46, height: 14)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.22))
                        .padding(2)
                )
            RoundedRectangle(cornerRadius: 3)
                .fill(isSelected ? CoolinarTheme.accent : midBody)
                .frame(width: 48, height: 14)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.18))
                        .padding(2)
                )
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(darkBody)
                .frame(width: 50, height: 12)
        }
    }

    private func dutchOvenIcon(isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CoolinarTheme.warning)
                .frame(width: 10, height: 4)
            RoundedRectangle(cornerRadius: 4)
                .fill(isSelected ? CoolinarTheme.accent : CoolinarTheme.warning.opacity(0.85))
                .frame(width: 52, height: 7)
            HStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 6, height: 4)
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 10,
                    bottomTrailingRadius: 10,
                    topTrailingRadius: 2
                )
                .fill(isSelected ? CoolinarTheme.accent : CoolinarTheme.warning)
                .frame(width: 48, height: 26)
                Capsule().fill(darkBody).frame(width: 6, height: 4)
            }
        }
    }

    private func grillIcon(isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(isSelected ? CoolinarTheme.accent : midBody)
                .frame(width: 56, height: 11)
            Capsule()
                .fill(Color.white.opacity(0.5))
                .frame(width: 22, height: 3)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(darkBody)
                .frame(width: 60, height: 10)
                .overlay(alignment: .trailing) {
                    Circle()
                        .fill(isSelected ? CoolinarTheme.warning : Color.white.opacity(0.4))
                        .frame(width: 4, height: 4)
                        .padding(.trailing, 5)
                }
        }
    }

    private func blenderIcon(isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(darkBody)
                .frame(width: 14, height: 4)
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(isSelected ? CoolinarTheme.accent : darkBody)
                .frame(width: 30, height: 5)
            HStack(alignment: .center, spacing: 0) {
                UnevenRoundedRectangle(
                    topLeadingRadius: 4,
                    bottomLeadingRadius: 6,
                    bottomTrailingRadius: 6,
                    topTrailingRadius: 4
                )
                .fill(isSelected ? CoolinarTheme.accent.opacity(0.28) : Color.white.opacity(0.55))
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 4,
                        bottomLeadingRadius: 6,
                        bottomTrailingRadius: 6,
                        topTrailingRadius: 4
                    )
                    .stroke(isSelected ? CoolinarTheme.accent : midBody, lineWidth: 1.5)
                )
                .overlay(alignment: .leading) {
                    VStack(alignment: .leading, spacing: 4) {
                        Capsule().fill(midBody.opacity(0.6)).frame(width: 8, height: 1.5)
                        Capsule().fill(midBody.opacity(0.6)).frame(width: 6, height: 1.5)
                        Capsule().fill(midBody.opacity(0.6)).frame(width: 8, height: 1.5)
                    }
                    .padding(.leading, 5)
                }
                .frame(width: 26, height: 28)

                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(isSelected ? CoolinarTheme.accent : midBody, lineWidth: 2)
                    .frame(width: 7, height: 16)
                    .offset(x: -1)
            }
            UnevenRoundedRectangle(
                topLeadingRadius: 4,
                bottomLeadingRadius: 6,
                bottomTrailingRadius: 6,
                topTrailingRadius: 4
            )
            .fill(isSelected ? CoolinarTheme.accent : darkBody)
            .frame(width: 32, height: 16)
            .overlay {
                Circle()
                    .fill(isSelected ? CoolinarTheme.warning : Color.white.opacity(0.8))
                    .frame(width: 5, height: 5)
            }
            .offset(x: -3)
        }
    }

    private func airFryerIcon(isSelected: Bool) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? CoolinarTheme.accent : darkBody)
                .frame(width: 52, height: 64)

            VStack(spacing: 10) {
                Circle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 14, height: 14)
                    .overlay(
                        Circle()
                            .fill(isSelected ? CoolinarTheme.warning : Color.white.opacity(0.75))
                            .frame(width: 5, height: 5)
                    )

                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.black.opacity(0.28))
                    .frame(width: 40, height: 24)
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(Color.white.opacity(0.7))
                            .frame(width: 16, height: 3)
                            .padding(.top, 5)
                    }
            }
            .padding(.bottom, 6)
        }
    }

    private func fryingPanIcon(isSelected: Bool) -> some View {
        HStack(alignment: .center, spacing: -2) {
            Capsule()
                .fill(darkBody)
                .frame(width: 22, height: 5)
                .rotationEffect(.degrees(-8))
                .offset(y: -2)

            UnevenRoundedRectangle(
                topLeadingRadius: 2,
                bottomLeadingRadius: 8,
                bottomTrailingRadius: 8,
                topTrailingRadius: 2
            )
            .fill(isSelected ? CoolinarTheme.warning : midBody)
            .frame(width: 50, height: 16)
            .overlay(alignment: .top) {
                Capsule()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 36, height: 2)
                    .padding(.top, 2)
            }
        }
    }

    private func potIcon(isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(darkBody)
                .frame(width: 12, height: 4)
            RoundedRectangle(cornerRadius: 3)
                .fill(isSelected ? CoolinarTheme.accent : midBody)
                .frame(width: 52, height: 6)
            HStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 5, height: 4)
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 8,
                    bottomTrailingRadius: 8,
                    topTrailingRadius: 2
                )
                .fill(isSelected ? CoolinarTheme.accent : midBody)
                .frame(width: 48, height: 32)
                Capsule().fill(darkBody).frame(width: 5, height: 4)
            }
        }
    }

    private func multicookerIcon(isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(darkBody)
                .frame(width: 16, height: 4)
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? CoolinarTheme.accent : midBody)
                .frame(width: 56, height: 48)
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(darkBody)
                        .frame(width: 56, height: 12)
                }
                .overlay(alignment: .bottom) {
                    HStack(spacing: 4) {
                        Circle().fill(CoolinarTheme.warning).frame(width: 5, height: 5)
                        RoundedRectangle(cornerRadius: 2).fill(Color.black.opacity(0.35)).frame(width: 18, height: 8)
                    }
                    .padding(.bottom, 10)
                }
        }
    }

    private func ovenCabinet(isSelected: Bool) -> some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? CoolinarTheme.accent.opacity(0.18) : cabinetColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isSelected ? CoolinarTheme.accent : cabinetBorder, lineWidth: isSelected ? 2.5 : 1.5)
                    )

                VStack(spacing: 8) {
                    // Ручки конфорок/духовки сверху
                    HStack(spacing: 10) {
                        Circle().fill(darkBody).frame(width: 7, height: 7)
                        Circle().fill(darkBody).frame(width: 7, height: 7)
                        Spacer()
                        Text("Духовка")
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? CoolinarTheme.accent : .secondary)
                        Spacer()
                        Circle().fill(darkBody).frame(width: 7, height: 7)
                    }
                    .padding(.horizontal, 12)

                    // Ручка дверцы
                    Capsule()
                        .fill(midBody)
                        .frame(width: 92, height: 5)

                    // Стеклянное окно духовки
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? CoolinarTheme.accent : darkBody)
                        .frame(width: 104, height: 54)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? CoolinarTheme.warning.opacity(0.35) : Color.white.opacity(0.06))
                                .padding(6)
                        )
                }
                .padding(.vertical, 8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 112)
            .scaleEffect(isSelected ? 1.03 : 1.0)
        }
    }
}

/// Переиспользуемая flat-иллюстрация выбранного прибора для плашек в карточке и редакторе рецепта.
struct KitchenApplianceIllustration: View {
    let method: CookingMethod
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
        switch method {
        case .microwave:
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isAccent ? CoolinarTheme.accent : darkBody)
                    .frame(width: 68, height: 42)
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                        .frame(width: 40, height: 28)
                    VStack(spacing: 4) {
                        Circle().fill(Color.white.opacity(0.85)).frame(width: 5, height: 5)
                        Circle().fill(Color.white.opacity(0.85)).frame(width: 5, height: 5)
                        RoundedRectangle(cornerRadius: 1.5).fill(CoolinarTheme.warning).frame(width: 7, height: 3)
                    }
                }
            }
        case .airFryer:
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isAccent ? CoolinarTheme.accent : darkBody)
                    .frame(width: 44, height: 54)
                VStack(spacing: 8) {
                    Circle()
                        .fill(CoolinarTheme.warning)
                        .frame(width: 6, height: 6)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.black.opacity(0.28))
                        .frame(width: 34, height: 20)
                        .overlay(alignment: .top) {
                            Capsule()
                                .fill(Color.white.opacity(0.7))
                                .frame(width: 14, height: 2.5)
                                .padding(.top, 4)
                        }
                }
                .padding(.bottom, 5)
            }
        case .frying:
            HStack(alignment: .center, spacing: -2) {
                Capsule()
                    .fill(darkBody)
                    .frame(width: 20, height: 5)
                    .rotationEffect(.degrees(-8))
                    .offset(y: -2)
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 8,
                    bottomTrailingRadius: 8,
                    topTrailingRadius: 2
                )
                .fill(isAccent ? CoolinarTheme.warning : midBody)
                .frame(width: 48, height: 16)
            }
        case .stovetop:
            VStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 12, height: 4)
                RoundedRectangle(cornerRadius: 3).fill(isAccent ? CoolinarTheme.accent : midBody).frame(width: 48, height: 6)
                HStack(spacing: 0) {
                    Capsule().fill(darkBody).frame(width: 5, height: 4)
                    UnevenRoundedRectangle(
                        topLeadingRadius: 2,
                        bottomLeadingRadius: 8,
                        bottomTrailingRadius: 8,
                        topTrailingRadius: 2
                    )
                    .fill(isAccent ? CoolinarTheme.accent : midBody)
                    .frame(width: 44, height: 30)
                    Capsule().fill(darkBody).frame(width: 5, height: 4)
                }
            }
        case .oven:
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isAccent ? CoolinarTheme.accent.opacity(0.18) : Color(uiColor: .tertiarySystemFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(isAccent ? CoolinarTheme.accent : Color.secondary.opacity(0.3), lineWidth: 1.5)
                )
                .frame(width: 66, height: 50)
                .overlay {
                    VStack(spacing: 5) {
                        Capsule().fill(midBody).frame(width: 46, height: 3)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(isAccent ? CoolinarTheme.accent : darkBody)
                            .frame(width: 50, height: 28)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(CoolinarTheme.warning.opacity(0.35))
                                    .padding(4)
                            )
                    }
                }
        case .stewing:
            VStack(spacing: 0) {
                Capsule().fill(CoolinarTheme.warning).frame(width: 10, height: 4)
                RoundedRectangle(cornerRadius: 4).fill(CoolinarTheme.warning.opacity(0.85)).frame(width: 48, height: 6)
                HStack(spacing: 0) {
                    Capsule().fill(darkBody).frame(width: 5, height: 4)
                    UnevenRoundedRectangle(
                        topLeadingRadius: 2,
                        bottomLeadingRadius: 10,
                        bottomTrailingRadius: 10,
                        topTrailingRadius: 2
                    )
                    .fill(isAccent ? CoolinarTheme.accent : CoolinarTheme.warning)
                    .frame(width: 44, height: 24)
                    Capsule().fill(darkBody).frame(width: 5, height: 4)
                }
            }
        case .steaming:
            VStack(spacing: 1) {
                Capsule().fill(midBody).frame(width: 10, height: 3)
                RoundedRectangle(cornerRadius: 3).fill(isAccent ? CoolinarTheme.accent : midBody).frame(width: 42, height: 12)
                RoundedRectangle(cornerRadius: 3).fill(isAccent ? CoolinarTheme.accent : midBody).frame(width: 44, height: 12)
                RoundedRectangle(cornerRadius: 4).fill(darkBody).frame(width: 46, height: 10)
            }
        case .grill:
            VStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 4).fill(isAccent ? CoolinarTheme.accent : midBody).frame(width: 58, height: 11)
                Capsule().fill(Color.white.opacity(0.5)).frame(width: 20, height: 2.5)
                RoundedRectangle(cornerRadius: 4).fill(darkBody).frame(width: 62, height: 10)
            }
        case .slowCooker:
            VStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 14, height: 3.5)
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isAccent ? CoolinarTheme.accent : midBody)
                    .frame(width: 50, height: 44)
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: 5).fill(darkBody).frame(width: 50, height: 10)
                    }
                    .overlay(alignment: .bottom) {
                        HStack(spacing: 3) {
                            Circle().fill(CoolinarTheme.warning).frame(width: 4, height: 4)
                            RoundedRectangle(cornerRadius: 1.5).fill(Color.black.opacity(0.35)).frame(width: 16, height: 7)
                        }
                        .padding(.bottom, 8)
                    }
            }
        case .blender:
            VStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 12, height: 3.5)
                RoundedRectangle(cornerRadius: 3).fill(isAccent ? CoolinarTheme.accent : darkBody).frame(width: 28, height: 5)
                HStack(alignment: .center, spacing: 0) {
                    UnevenRoundedRectangle(
                        topLeadingRadius: 4,
                        bottomLeadingRadius: 6,
                        bottomTrailingRadius: 6,
                        topTrailingRadius: 4
                    )
                    .fill(isAccent ? CoolinarTheme.accent.opacity(0.28) : Color.white.opacity(0.55))
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 4,
                            bottomLeadingRadius: 6,
                            bottomTrailingRadius: 6,
                            topTrailingRadius: 4
                        )
                        .stroke(isAccent ? CoolinarTheme.accent : midBody, lineWidth: 1.5)
                    )
                    .overlay(alignment: .leading) {
                        VStack(alignment: .leading, spacing: 4) {
                            Capsule().fill(midBody.opacity(0.6)).frame(width: 7, height: 1.5)
                            Capsule().fill(midBody.opacity(0.6)).frame(width: 5, height: 1.5)
                            Capsule().fill(midBody.opacity(0.6)).frame(width: 7, height: 1.5)
                        }
                        .padding(.leading, 4)
                    }
                    .frame(width: 24, height: 26)

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .stroke(isAccent ? CoolinarTheme.accent : midBody, lineWidth: 2)
                        .frame(width: 6, height: 15)
                        .offset(x: -1)
                }
                UnevenRoundedRectangle(
                    topLeadingRadius: 4,
                    bottomLeadingRadius: 6,
                    bottomTrailingRadius: 6,
                    topTrailingRadius: 4
                )
                .fill(isAccent ? CoolinarTheme.accent : darkBody)
                .frame(width: 30, height: 15)
                .overlay {
                    Circle()
                        .fill(CoolinarTheme.warning)
                        .frame(width: 5, height: 5)
                }
                .offset(x: -2.5)
            }
        case .noCook:
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Circle().fill(CoolinarTheme.accent).frame(width: 10, height: 10)
                    Circle().fill(CoolinarTheme.warning).frame(width: 9, height: 9)
                }
                UnevenRoundedRectangle(
                    topLeadingRadius: 4,
                    bottomLeadingRadius: 16,
                    bottomTrailingRadius: 16,
                    topTrailingRadius: 4
                )
                .fill(midBody)
                .frame(width: 50, height: 22)
            }
        }
    }
}
