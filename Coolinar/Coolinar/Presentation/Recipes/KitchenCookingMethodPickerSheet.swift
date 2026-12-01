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
                        Label("Без готовки", systemImage: "leaf")
                            .font(.subheadline.weight(selected == .noCook ? .semibold : .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                selected == .noCook
                                    ? CoolinarTheme.olive
                                    : Color(uiColor: .secondarySystemGroupedBackground),
                                in: Capsule()
                            )
                            .foregroundStyle(selected == .noCook ? .white : .primary)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if let selected {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(CoolinarTheme.olive)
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
        light: Color(red: 0.965, green: 0.925, blue: 0.863), // тёплый кремовый как на референсе
        dark: Color(red: 0.145, green: 0.145, blue: 0.133)
    )
    private let shelfColor = Color(
        light: Color(red: 0.875, green: 0.808, blue: 0.714),
        dark: Color(red: 0.255, green: 0.243, blue: 0.216)
    )
    private let cabinetColor = Color(
        light: Color(red: 0.929, green: 0.878, blue: 0.804),
        dark: Color(red: 0.188, green: 0.188, blue: 0.173)
    )
    private let cabinetBorder = Color(
        light: Color(red: 0.847, green: 0.784, blue: 0.694),
        dark: Color(red: 0.275, green: 0.271, blue: 0.247)
    )
    private let darkBody = Color(
        light: Color(red: 0.204, green: 0.188, blue: 0.169),
        dark: Color(red: 0.290, green: 0.282, blue: 0.263)
    )
    private let midBody = Color(
        light: Color(red: 0.345, green: 0.322, blue: 0.294),
        dark: Color(red: 0.420, green: 0.408, blue: 0.384)
    )

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя полка с приборами
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 12) {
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
                }
                .padding(.horizontal, 14)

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
                                    .fill(selected == .frying ? CoolinarTheme.warmAmber : Color.white.opacity(0.25))
                                    .frame(width: 4, height: 4)
                                Circle()
                                    .fill(selected == .stovetop ? CoolinarTheme.olive : Color.white.opacity(0.25))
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
                    .foregroundStyle(isSelected ? CoolinarTheme.olive : .secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? CoolinarTheme.olive.opacity(0.14) : Color.clear,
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
                .fill(isSelected ? CoolinarTheme.olive : darkBody)
                .frame(width: 78, height: 46)

            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.black.opacity(0.35))
                    .frame(width: 46, height: 32)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )

                VStack(spacing: 5) {
                    Circle().fill(Color.white.opacity(0.85)).frame(width: 6, height: 6)
                    Circle().fill(Color.white.opacity(0.85)).frame(width: 6, height: 6)
                    RoundedRectangle(cornerRadius: 2).fill(CoolinarTheme.warmAmber).frame(width: 8, height: 4)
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
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 46, height: 14)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.22))
                        .padding(2)
                )
            RoundedRectangle(cornerRadius: 3)
                .fill(isSelected ? CoolinarTheme.olive : midBody)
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
                .fill(CoolinarTheme.warmAmber)
                .frame(width: 10, height: 4)
            RoundedRectangle(cornerRadius: 4)
                .fill(isSelected ? CoolinarTheme.olive : CoolinarTheme.warmAmber.opacity(0.85))
                .frame(width: 52, height: 7)
            HStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 6, height: 4)
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 10,
                    bottomTrailingRadius: 10,
                    topTrailingRadius: 2
                )
                .fill(isSelected ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
                .frame(width: 48, height: 26)
                Capsule().fill(darkBody).frame(width: 6, height: 4)
            }
        }
    }

    private func grillIcon(isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 64, height: 12)
            Capsule()
                .fill(Color.white.opacity(0.5))
                .frame(width: 24, height: 3)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(darkBody)
                .frame(width: 68, height: 11)
                .overlay(alignment: .trailing) {
                    Circle()
                        .fill(isSelected ? CoolinarTheme.warmAmber : Color.white.opacity(0.4))
                        .frame(width: 4, height: 4)
                        .padding(.trailing, 6)
                }
        }
    }

    private func airFryerIcon(isSelected: Bool) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? CoolinarTheme.olive : darkBody)
                .frame(width: 52, height: 64)

            VStack(spacing: 10) {
                Circle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 14, height: 14)
                    .overlay(
                        Circle()
                            .fill(isSelected ? CoolinarTheme.warmAmber : Color.white.opacity(0.75))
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
            .fill(isSelected ? CoolinarTheme.warmAmber : midBody)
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
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 52, height: 6)
            HStack(spacing: 0) {
                Capsule().fill(darkBody).frame(width: 5, height: 4)
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 8,
                    bottomTrailingRadius: 8,
                    topTrailingRadius: 2
                )
                .fill(isSelected ? CoolinarTheme.olive : midBody)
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
                .fill(isSelected ? CoolinarTheme.olive : midBody)
                .frame(width: 56, height: 48)
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(darkBody)
                        .frame(width: 56, height: 12)
                }
                .overlay(alignment: .bottom) {
                    HStack(spacing: 4) {
                        Circle().fill(CoolinarTheme.warmAmber).frame(width: 5, height: 5)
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
                    .fill(isSelected ? CoolinarTheme.olive.opacity(0.18) : cabinetColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isSelected ? CoolinarTheme.olive : cabinetBorder, lineWidth: isSelected ? 2.5 : 1.5)
                    )

                VStack(spacing: 8) {
                    // Ручки конфорок/духовки сверху
                    HStack(spacing: 10) {
                        Circle().fill(darkBody).frame(width: 7, height: 7)
                        Circle().fill(darkBody).frame(width: 7, height: 7)
                        Spacer()
                        Text("Духовка")
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? CoolinarTheme.olive : .secondary)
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
                        .fill(isSelected ? CoolinarTheme.olive : darkBody)
                        .frame(width: 104, height: 54)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? CoolinarTheme.warmAmber.opacity(0.35) : Color.white.opacity(0.06))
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
