import SwiftUI

struct OnboardingView: View {
    let dependencies: AppDependencies
    let onComplete: () -> Void

    @State private var step = 0
    @State private var defaultServings = 2
    @State private var currency = CoolinarCurrency.defaultCode
    @State private var enabledMealTypes: Set<MealType> = [.breakfast, .lunch, .dinner]
    @State private var cookingWeekdays: Set<Int> = [1, 3, 6]
    @State private var isSaving = false
    @State private var showAuthSheet = false

    private let currencies: [(code: String, label: String)] = [
        ("BYN", "BYN"),
        ("RUB", "₽"),
        ("USD", "$"),
        ("EUR", "€")
    ]

    private let weekdays: [(id: Int, short: String, full: String)] = [
        (1, "Пн", "Понедельник"),
        (2, "Вт", "Вторник"),
        (3, "Ср", "Среда"),
        (4, "Чт", "Четверг"),
        (5, "Пт", "Пятница"),
        (6, "Сб", "Суббота"),
        (7, "Вс", "Воскресенье")
    ]

    var body: some View {
        VStack(spacing: 0) {
            topProgressHeader

            TabView(selection: $step) {
                welcomeStep
                    .tag(0)
                servingsAndMealsStep
                    .tag(1)
                cookingDaysStep
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.snappy, value: step)

            bottomActionButton
        }
        .background(CoolinarTheme.warmBackground.ignoresSafeArea())
        .task {
            await loadSettings()
        }
        .sheet(isPresented: $showAuthSheet) {
            AuthView(authManager: dependencies.authManager)
        }
        .onChange(of: dependencies.authManager.state) { _, _ in
            Task { await loadSettings() }
        }
    }

    // MARK: - Верхний прогресс

    private var topProgressHeader: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button {
                    withAnimation(.snappy) {
                        step -= 1
                    }
                } label: {
                    CoolinarIconView(icon: .back, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 34)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                }
                .buttonStyle(.plain)
            } else {
                Spacer().frame(width: 34, height: 34)
            }

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { idx in
                    Capsule()
                        .fill(idx <= step ? CoolinarTheme.accent : CoolinarTheme.neutralSoft)
                        .frame(height: 5)
                }
            }

            Button("Пропустить") {
                Task { await finishOnboarding() }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .buttonStyle(.plain)
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Шаг 1: Приветствие

    private var welcomeStep: some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(
                            Color(
                                light: Color(red: 0.945, green: 0.953, blue: 0.941),
                                dark: Color(red: 0.118, green: 0.125, blue: 0.118)
                            )
                        )
                        .frame(height: 190)

                    HStack(spacing: 22) {
                        DishCategoryIllustration(category: .soups, isAccent: true)
                            .scaleEffect(1.15)
                        KitchenApplianceIllustration(method: .airFryer, isAccent: true)
                            .scaleEffect(1.15)
                        DishCategoryIllustration(category: .breadBaking, isAccent: true)
                            .scaleEffect(1.05)
                    }
                }

                VStack(spacing: 8) {
                    Text("Добро пожаловать в Coolinar")
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)

                    Text("Умная домашняя кухня: от учёта продуктов до пошаговой готовки.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 12) {
                    featureRow(
                        icon: .tabPantry,
                        title: "Умные запасы",
                        subtitle: "Контроль остатков, цен и скорого срока годности"
                    )
                    featureRow(
                        icon: .tabCart,
                        title: "Автосписок покупок",
                        subtitle: "Меню само посчитает, чего не хватает дома"
                    )
                    featureRow(
                        icon: .flame,
                        title: "Готовка с таймерами",
                        subtitle: "Готовьте одно или несколько блюд с автосписанием"
                    )
                }
            }
            .padding()
        }
    }

    private func featureRow(icon: CoolinarIcon, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            CoolinarIconView(icon: icon, size: CoolinarIconSize.toolbar)
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .background(CoolinarTheme.neutralSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .coolinarCardStyle()
    }

    // MARK: - Шаг 2: Порции, валюта и приёмы пищи

    private var servingsAndMealsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Семья и приёмы пищи")
                        .font(.title2.weight(.bold))
                    Text("Настроим базовые порции, валюту и слоты меню на день.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    RecipeBentoTile(title: "Порций по умолчанию", subtitle: "На 1 приём") {
                        HStack(spacing: 14) {
                            Button {
                                defaultServings = max(1, defaultServings - 1)
                            } label: {
                                CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                                    .font(.subheadline.weight(.semibold))
                                    .frame(width: 32, height: 32)
                                    .background(CoolinarTheme.neutralSoft, in: Circle())
                                    .foregroundStyle(.primary)
                            }
                            .buttonStyle(.plain)

                            Text("\(defaultServings)")
                                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())

                            Button {
                                defaultServings = min(12, defaultServings + 1)
                            } label: {
                                CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                                    .font(.subheadline.weight(.semibold))
                                    .frame(width: 32, height: 32)
                                    .background(CoolinarTheme.accent, in: Circle())
                                    .foregroundStyle(CoolinarTheme.accentForeground)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    RecipeBentoTile(title: "Валюта", subtitle: "Цены и бюджет") {
                        HStack(spacing: 6) {
                            ForEach(currencies, id: \.code) { item in
                                let active = currency == item.code
                                Button {
                                    currency = item.code
                                } label: {
                                    Text(item.label)
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 8)
                                        .background(
                                            active ? CoolinarTheme.accent : CoolinarTheme.neutralSoft,
                                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        )
                                        .foregroundStyle(active ? CoolinarTheme.accentForeground : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Приёмы пищи на Главной")
                        .font(.headline)

                    ForEach(MealType.allCases, id: \.self) { type in
                        let isEnabled = enabledMealTypes.contains(type)
                        Button {
                            withAnimation(.snappy) {
                                if isEnabled {
                                    if enabledMealTypes.count > 1 {
                                        enabledMealTypes.remove(type)
                                    }
                                } else {
                                    enabledMealTypes.insert(type)
                                }
                            }
                        } label: {
                            HStack {
                                Text(type.localizedTitle)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                Spacer()
                                CoolinarIconView(icon: isEnabled ? .checkmarkCircle : .circle, size: CoolinarIconSize.toolbar)
                                    .font(.title3)
                                    .foregroundStyle(isEnabled ? CoolinarTheme.positive : .secondary)
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if type != MealType.allCases.last {
                            Divider()
                        }
                    }
                }
                .coolinarCardStyle()
            }
            .padding()
        }
    }

    // MARK: - Шаг 3: Дни готовки

    private var cookingDaysStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Когда вы обычно готовите?")
                        .font(.title2.weight(.bold))
                    Text("Эти дни помогут планировать покупки и заготовки на неделю.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 10) {
                    ForEach(weekdays, id: \.id) { day in
                        let active = cookingWeekdays.contains(day.id)
                        Button {
                            withAnimation(.snappy) {
                                if active {
                                    cookingWeekdays.remove(day.id)
                                } else {
                                    cookingWeekdays.insert(day.id)
                                }
                            }
                        } label: {
                            HStack {
                                Text(day.short)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(active ? CoolinarTheme.accentForeground : .primary)
                                    .frame(width: 32, height: 32)
                                    .background(
                                        active ? CoolinarTheme.accent : CoolinarTheme.neutralSoft,
                                        in: Circle()
                                    )

                                Text(day.full)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)

                                Spacer()

                                CoolinarIconView(icon: active ? .checkmarkCircle : .circle, size: CoolinarIconSize.toolbar)
                                    .font(.title3)
                                    .foregroundStyle(active ? CoolinarTheme.positive : .secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if day.id != weekdays.last?.id {
                            Divider()
                        }
                    }
                }
                .coolinarCardStyle()
            }
            .padding()
        }
    }

    // MARK: - Кнопка действия внизу

    private var bottomActionButton: some View {
        VStack(spacing: 8) {
            Button {
                if step < 2 {
                    withAnimation(.snappy) {
                        step += 1
                    }
                } else {
                    Task { await finishOnboarding() }
                }
            } label: {
                Text(step < 2 ? "Далее" : "Начать пользоваться")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(CoolinarTheme.accentForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(CoolinarTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
            .accessibilityIdentifier("onboarding.nextButton")

            if step == 0 {
                if case .authenticated(_, let email, _, _, _, _) = dependencies.authManager.state {
                    Text("Аккаунт подключён: \(email)")
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.positive)
                } else {
                    Button("Уже есть аккаунт? Войти") {
                        showAuthSheet = true
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .padding(.top, 2)
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    private func loadSettings() async {
        if let existing = try? await dependencies.plannerSettingsRepository.fetch(householdID: dependencies.currentHouseholdID) {
            defaultServings = existing.defaultServings
            currency = existing.currency
            if !existing.enabledMealTypes.isEmpty {
                enabledMealTypes = Set(existing.enabledMealTypes)
            }
            if !existing.cookingWeekdays.isEmpty {
                cookingWeekdays = Set(existing.cookingWeekdays)
            }
        }
    }

    private func finishOnboarding() async {
        isSaving = true
        let orderedMeals = MealType.allCases.filter { enabledMealTypes.contains($0) }
        let settings = PlannerSettings(
            householdID: dependencies.currentHouseholdID,
            defaultServings: defaultServings,
            cookingWeekdays: cookingWeekdays.sorted(),
            enabledMealTypes: orderedMeals.isEmpty ? [.breakfast, .lunch, .dinner] : orderedMeals,
            currency: currency,
            updatedAt: Date()
        )
        CoolinarCurrency.currentCode = currency
        try? await dependencies.plannerSettingsRepository.save(settings)
        isSaving = false
        onComplete()
    }
}
