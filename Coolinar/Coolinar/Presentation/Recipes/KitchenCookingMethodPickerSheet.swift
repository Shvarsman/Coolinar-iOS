import SwiftUI

/// Интерактивный выбор способа готовки на скандинавской кухне с 3D-миниатюрами:
/// верхняя дубовая полка (СВЧ, пароварка, тушение, гриль, блендер),
/// столешница и индукционная плита (аэрогриль, варка, жарка, мультиварка)
/// и нижний шкаф со встроенной духовкой.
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
                                size: 24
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

// MARK: - Scandinavian Kitchen Scene

private struct KitchenFlatScene: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selected: CookingMethod?

    private let wallTop = Color(
        light: Color(red: 0.962, green: 0.958, blue: 0.948),
        dark: Color(red: 0.125, green: 0.125, blue: 0.122)
    )
    private let wallBottom = Color(
        light: Color(red: 0.922, green: 0.916, blue: 0.902),
        dark: Color(red: 0.095, green: 0.095, blue: 0.093)
    )
    private let tileLine = Color(
        light: Color.black.opacity(0.045),
        dark: Color.white.opacity(0.045)
    )
    private let oakTop = Color(
        light: Color(red: 0.825, green: 0.720, blue: 0.590),
        dark: Color(red: 0.365, green: 0.300, blue: 0.235)
    )
    private let oakEdge = Color(
        light: Color(red: 0.690, green: 0.575, blue: 0.440),
        dark: Color(red: 0.265, green: 0.215, blue: 0.165)
    )
    private let stoneTop = Color(
        light: Color(red: 0.900, green: 0.896, blue: 0.886),
        dark: Color(red: 0.240, green: 0.240, blue: 0.238)
    )
    private let stoneBottom = Color(
        light: Color(red: 0.825, green: 0.820, blue: 0.808),
        dark: Color(red: 0.180, green: 0.180, blue: 0.178)
    )
    private let cabinetTop = Color(
        light: Color(red: 0.915, green: 0.912, blue: 0.904),
        dark: Color(red: 0.168, green: 0.170, blue: 0.168)
    )
    private let cabinetBottom = Color(
        light: Color(red: 0.868, green: 0.864, blue: 0.854),
        dark: Color(red: 0.130, green: 0.132, blue: 0.130)
    )
    private let cabinetBorder = Color(
        light: Color(red: 0.805, green: 0.800, blue: 0.788),
        dark: Color(red: 0.245, green: 0.248, blue: 0.244)
    )

    var body: some View {
        VStack(spacing: 0) {
            // 1. Верхняя дубовая полка с приборами
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 2) {
                    applianceButton(.microwave, label: "СВЧ", size: 50)
                    applianceButton(.steaming, label: "Пароварка", size: 52)
                    applianceButton(.stewing, label: "Тушение", size: 50)
                    applianceButton(.grill, label: "Гриль", size: 52)
                    applianceButton(.blender, label: "Блендер", size: 52)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 4)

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
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.16), radius: 6, y: 4)
            }
            .padding(.horizontal, 12)
            .padding(.top, 20)

            Spacer(minLength: 28)

            // 2. Столешница + индукционная плита
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 6) {
                    applianceButton(.airFryer, label: "Аэрогриль", size: 60)

                    // Индукционная варочная панель с кастрюлей и сковородой
                    VStack(spacing: 3) {
                        HStack(alignment: .bottom, spacing: 4) {
                            applianceButton(.stovetop, label: "Варка", size: 56)
                            applianceButton(.frying, label: "Жарка", size: 58)
                        }
                        .padding(.horizontal, 6)
                        .padding(.top, 6)
                        .padding(.bottom, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(red: 0.12, green: 0.125, blue: 0.13).opacity(colorScheme == .dark ? 0.85 : 0.10))
                        )
                    }

                    applianceButton(.slowCooker, label: "Мультиварка", size: 58)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 4)

                // Каменная столешница
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.60))
                        .frame(height: 1)
                    LinearGradient(
                        colors: [stoneTop, stoneBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 13)
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.40 : 0.12), radius: 6, y: 3)
            }
            .padding(.horizontal, 8)

            // 3. Нижний шкаф со встроенной 3D-духовкой
            HStack(spacing: 8) {
                cabinetDoor
                    .frame(maxWidth: .infinity)

                VStack(spacing: 4) {
                    applianceButton(.oven, label: "Духовка", size: 84, insideNiche: true)
                }
                .frame(width: 118, height: 118)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.black.opacity(colorScheme == .dark ? 0.34 : 0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(selected == .oven ? sectionAccent.accent.opacity(0.65) : cabinetBorder.opacity(0.6), lineWidth: selected == .oven ? 1.5 : 1)
                )

                cabinetDoor
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: [cabinetTop, cabinetBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: 4,
                    bottomLeadingRadius: 24,
                    bottomTrailingRadius: 24,
                    topTrailingRadius: 4,
                    style: .continuous
                )
            )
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
                // Деликатный скандинавский фартук (плиточная сетка)
                Canvas { context, size in
                    let stepX: CGFloat = 28
                    let stepY: CGFloat = 28
                    var path = Path()
                    var x: CGFloat = stepX
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: size.height * 0.24))
                        path.addLine(to: CGPoint(x: x, y: size.height * 0.68))
                        x += stepX
                    }
                    var y: CGFloat = size.height * 0.28
                    while y < size.height * 0.68 {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                        y += stepY
                    }
                    context.stroke(path, with: .color(tileLine), lineWidth: 0.75)
                }
                RadialGradient(
                    colors: [Color.white.opacity(colorScheme == .dark ? 0.06 : 0.42), .clear],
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

    private var cabinetDoor: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.03 : 0.35))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(cabinetBorder.opacity(0.55), lineWidth: 1)
                )
            Capsule()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 24, height: 3.5)
                .padding(.top, 12)
        }
        .frame(height: 112)
    }

    private func applianceButton(
        _ method: CookingMethod,
        label: String,
        size: CGFloat,
        insideNiche: Bool = false
    ) -> some View {
        let isSelected = selected == method
        let glow = method.adaptivePalette.glowColor

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                selected = (selected == method) ? nil : method
            }
        } label: {
            VStack(spacing: insideNiche ? 2 : 4) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(glow)
                            .frame(width: size, height: size)
                            .blur(radius: 12)
                            .opacity(colorScheme == .dark ? 0.55 : 0.45)
                    }
                    KitchenApplianceIllustration(
                        method: method,
                        isAccent: isSelected,
                        size: size
                    )
                    .scaleEffect(isSelected ? 1.12 : 1.0)
                    .offset(y: isSelected ? -3 : 0)
                }
                .frame(height: insideNiche ? size : size + 4)

                Text(label)
                    .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .padding(.horizontal, isSelected ? 6 : 2)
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
        .accessibilityLabel(method.localizedTitle)
    }
}

// MARK: - 3D Editorial Kitchen Appliance Miniatures

struct KitchenApplianceIllustration: View {
    let method: CookingMethod
    let isAccent: Bool
    var size: CGFloat = 68

    init(method: CookingMethod, isAccent: Bool = true, size: CGFloat = 68) {
        self.method = method
        self.isAccent = isAccent
        self.size = size
    }

    var body: some View {
        Image(method.illustrationAssetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .opacity(isAccent ? 1.0 : 0.90)
            .shadow(
                color: .black.opacity(isAccent ? 0.22 : 0.12),
                radius: max(2, size * 0.08),
                y: max(1, size * 0.04)
            )
    }
}
