import SwiftUI

struct TodayAndMenuView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: TodayAndMenuViewModel
    @State private var isShowingSmartPlanner = false
    @State private var isShowingAddSlot = false
    @State private var preselectedRecipeForSlot: Recipe?
    @State private var isShowingProfile = false
    @State private var isShowingCookingSetup = false

    private let ruLocale = Locale(identifier: "ru_RU")
    private let weekdayHeaders = ["П", "В", "С", "Ч", "П", "С", "В"]

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: TodayAndMenuViewModel(dependencies: dependencies))
    }

    private var canStartCooking: Bool {
        !viewModel.pendingSlotsForCooking.isEmpty || !viewModel.readyToCookRecipes.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                calendarSection
                dayPlanSection

                if !viewModel.expiringSoonItems.isEmpty {
                    expiringSection
                }

                if !viewModel.readyToCookRecipes.isEmpty {
                    readyToCookSection
                }
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Главная")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    isShowingProfile = true
                } label: {
                    Image(systemName: "person.crop.circle")
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    isShowingSmartPlanner = true
                } label: {
                    Image(systemName: "sparkles")
                }

                Button {
                    isShowingAddSlot = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .task {
            await viewModel.load()
        }
        .navigationDestination(isPresented: $isShowingCookingSetup) {
            CookingSetupView(viewModel: viewModel) {
                isShowingCookingSetup = false
            }
        }
        .sheet(isPresented: $isShowingProfile) {
            ProfileSettingsView(dependencies: dependencies)
        }
        .sheet(isPresented: $isShowingSmartPlanner) {
            SmartPlannerSheet(
                recipes: viewModel.allRecipes,
                recipesByID: viewModel.recipesByID,
                defaultServings: viewModel.settings.defaultServings,
                onGenerate: { days, types, servings, mode in
                    viewModel.generateDraftPlan(daysCount: days, mealTypes: types, servings: servings, mode: mode)
                },
                onApply: { slots in
                    await viewModel.applyDraftPlan(slots)
                }
            )
        }
        .sheet(isPresented: $isShowingAddSlot) {
            AddMealSlotSheet(
                date: viewModel.selectedDate,
                recipes: viewModel.allRecipes,
                defaultServings: viewModel.settings.defaultServings
            ) { mealType, recipe, servings in
                await viewModel.addSlot(date: viewModel.selectedDate, mealType: mealType, recipe: recipe, servings: servings)
            }
        }
        .sheet(item: $preselectedRecipeForSlot) { recipe in
            AddMealSlotSheet(
                date: viewModel.selectedDate,
                recipes: viewModel.allRecipes,
                initialRecipe: recipe,
                defaultServings: viewModel.settings.defaultServings
            ) { mealType, chosenRecipe, servings in
                await viewModel.addSlot(date: viewModel.selectedDate, mealType: mealType, recipe: chosenRecipe, servings: servings)
            }
        }
    }

    // MARK: - Раскрывающийся календарь-лента

    private var calendarSection: some View {
        let monthTitle = viewModel.selectedDate
            .formatted(.dateTime.month(.wide).year().locale(ruLocale))
            .capitalized
        let isTodaySelected = Calendar.current.isDateInToday(viewModel.selectedDate)

        return VStack(spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    withAnimation(.snappy) {
                        viewModel.isMonthExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(monthTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Image(systemName: viewModel.isMonthExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                if !isTodaySelected {
                    Button("Сегодня") {
                        withAnimation(.snappy) {
                            viewModel.jumpToToday()
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CoolinarTheme.olive)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(CoolinarTheme.olive.opacity(0.12), in: Capsule())
                    .buttonStyle(.plain)
                }

                HStack(spacing: 4) {
                    Button {
                        withAnimation(.snappy) {
                            if viewModel.isMonthExpanded {
                                viewModel.shiftMonth(by: -1)
                            } else {
                                viewModel.shiftWeek(by: -1)
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.snappy) {
                            if viewModel.isMonthExpanded {
                                viewModel.shiftMonth(by: 1)
                            } else {
                                viewModel.shiftWeek(by: 1)
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { _, day in
                    Text(day)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                if viewModel.isMonthExpanded {
                    ForEach(Array(viewModel.visibleMonthDates.enumerated()), id: \.offset) { _, date in
                        if let date {
                            dayCell(date)
                        } else {
                            Color.clear
                                .frame(height: 38)
                        }
                    }
                } else {
                    ForEach(viewModel.visibleWeekDates, id: \.self) { date in
                        dayCell(date)
                    }
                }
            }
        }
        .coolinarCardStyle()
    }

    private func dayCell(_ date: Date) -> some View {
        let calendar = Calendar.current
        let isSelected = calendar.isDate(date, inSameDayAs: viewModel.selectedDate)
        let isToday = calendar.isDateInToday(date)
        let indicator = viewModel.dayIndicator(for: date)

        return Button {
            withAnimation(.snappy) {
                viewModel.selectedDate = calendar.startOfDay(for: date)
            }
        } label: {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(isSelected || isToday ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(isSelected ? .white : (isToday ? CoolinarTheme.olive : .primary))

                Circle()
                    .fill(dotColor(for: indicator, isSelected: isSelected))
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                isSelected
                    ? CoolinarTheme.olive
                    : (isToday ? CoolinarTheme.olive.opacity(0.10) : Color.clear),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private func dotColor(for indicator: DayMenuIndicator, isSelected: Bool) -> Color {
        switch indicator {
        case .none:
            return .clear
        case .allReady:
            return isSelected ? .white : CoolinarTheme.olive
        case .hasMissing:
            return isSelected ? .white.opacity(0.9) : CoolinarTheme.warmAmber
        }
    }

    // MARK: - Меню дня и кнопка «Готовить»

    private var dayPlanSection: some View {
        let daySlots = viewModel.slotsForSelectedDate
        let cookedCount = daySlots.filter { $0.slot.status.isCooked }.count

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Меню на \(viewModel.selectedDate.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale)))")
                        .font(.headline)

                    if !daySlots.isEmpty {
                        Text("Готово \(cookedCount) из \(daySlots.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if canStartCooking {
                    Button {
                        isShowingCookingSetup = true
                    } label: {
                        Label("Готовить", systemImage: "flame.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(CoolinarTheme.olive, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if daySlots.isEmpty {
                VStack(spacing: 10) {
                    Text("На этот день ничего не запланировано")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Button("Добавить блюдо") {
                            isShowingAddSlot = true
                        }
                        .buttonStyle(.bordered)
                        .tint(CoolinarTheme.olive)

                        Button {
                            isShowingSmartPlanner = true
                        } label: {
                            Label("Помощник", systemImage: "sparkles")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CoolinarTheme.olive)
                    }
                }
                .frame(maxWidth: .infinity)
                .coolinarCardStyle()
            } else {
                ForEach(daySlots) { item in
                    MealSlotCard(
                        item: item,
                        onToggleCooked: { Task { await viewModel.toggleSlotCooked(item) } },
                        onDelete: { Task { await viewModel.deleteSlot(id: item.id) } }
                    )
                }
            }
        }
    }

    // MARK: - Скоро истекает срок

    private var expiringSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Скоро истекает срок")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(viewModel.expiringSoonItems) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                ProductIconView(
                                    iconName: item.product.iconName,
                                    category: item.product.category,
                                    size: 32
                                )
                                Spacer()
                                Text(expiryBadgeText(daysLeft: item.daysLeft))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(item.isExpired ? .red : CoolinarTheme.warmAmber)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        (item.isExpired ? Color.red : CoolinarTheme.warmAmber).opacity(0.14),
                                        in: Capsule()
                                    )
                            }

                            Text(item.product.name)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)

                            Text(UnitConverter.formatBaseQuantity(item.fridgeItem.quantityInBaseUnit, baseUnit: item.product.baseUnit))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(width: 148, alignment: .leading)
                        .background(
                            CoolinarTheme.cardSurface,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                    }
                }
            }
        }
    }

    private func expiryBadgeText(daysLeft: Int) -> String {
        if daysLeft < 0 { return "Просрочено" }
        if daysLeft == 0 { return "Сегодня" }
        return "\(daysLeft) дн."
    }

    // MARK: - Можно приготовить сейчас

    private var readyToCookSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Можно приготовить сейчас")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.readyToCookRecipes) { recipe in
                        VStack(alignment: .leading, spacing: 0) {
                            if let path = recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                                RecipeImageView(path: path, contentMode: .fill)
                                    .frame(width: 172, height: 92)
                                    .clipped()
                            } else {
                                ZStack {
                                    CoolinarTheme.olive.opacity(0.10)
                                    DishCategoryIllustration(category: recipe.category, isAccent: true)
                                }
                                .frame(width: 172, height: 92)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(recipe.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)

                                HStack {
                                    if let minutes = recipe.prepTimeMinutes {
                                        Text("\(minutes) мин")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    } else {
                                        Text(recipe.difficulty.localizedTitle)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Button {
                                        preselectedRecipeForSlot = recipe
                                    } label: {
                                        Text("В меню")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(CoolinarTheme.olive, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(10)
                        }
                        .frame(width: 172)
                        .background(
                            CoolinarTheme.cardSurface,
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        }
    }
}

private struct MealSlotCard: View {
    let item: MealSlotDisplayItem
    let onToggleCooked: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                RecipeImageView(path: path, contentMode: .fill)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ZStack {
                    CoolinarTheme.olive.opacity(0.10)
                    DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                        .scaleEffect(0.72)
                }
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("\(item.slot.mealType.localizedTitle) • \(item.slot.servings) порц.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    Spacer()

                    if let cost = item.estimatedCost, cost > 0 {
                        Text("~\(Int(cost.rounded())) \(CoolinarCurrency.defaultCode)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(item.recipe.title)
                    .font(.headline)
                    .foregroundStyle(item.availability == .cooked ? .secondary : .primary)
                    .strikethrough(item.availability == .cooked)
                    .lineLimit(2)

                HStack {
                    statusBadge
                    Spacer()
                }
            }

            Menu {
                Button(action: onToggleCooked) {
                    Label(
                        item.slot.status.isCooked ? "Вернуть в план" : "Отметить приготовленным",
                        systemImage: item.slot.status.isCooked ? "arrow.uturn.backward" : "checkmark.circle"
                    )
                }

                Button(role: .destructive, action: onDelete) {
                    Label("Удалить из меню", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
            }
        }
        .padding(12)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            if item.availability == .cooked {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption2)
            }
            Text(item.availability.title)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(statusColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(statusColor.opacity(0.12), in: Capsule())
    }

    private var statusColor: Color {
        switch item.availability {
        case .cooked: return CoolinarTheme.olive
        case .readyToCook: return CoolinarTheme.sage
        case .missingIngredients: return CoolinarTheme.warmAmber
        }
    }
}

private struct AddMealSlotSheet: View {
    @Environment(\.dismiss) private var dismiss

    let date: Date
    let recipes: [Recipe]
    let initialRecipe: Recipe?
    let defaultServings: Int
    let onAdd: (MealType, Recipe, Int) async -> Void

    @State private var mealType: MealType = .dinner
    @State private var servings: Int

    private let ruLocale = Locale(identifier: "ru_RU")

    init(
        date: Date,
        recipes: [Recipe],
        initialRecipe: Recipe? = nil,
        defaultServings: Int,
        onAdd: @escaping (MealType, Recipe, Int) async -> Void
    ) {
        self.date = date
        self.recipes = recipes
        self.initialRecipe = initialRecipe
        self.defaultServings = defaultServings
        self.onAdd = onAdd
        _servings = State(initialValue: initialRecipe?.baseServings ?? defaultServings)
    }

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    ContentUnavailableView(
                        "Нет рецептов",
                        systemImage: "book.closed",
                        description: Text("Добавьте рецепты на вкладке «Рецепты», чтобы планировать меню.")
                    )
                } else {
                    Form {
                        Section("Параметры") {
                            Picker("Приём пищи", selection: $mealType) {
                                ForEach(MealType.allCases, id: \.self) { type in
                                    Text(type.localizedTitle).tag(type)
                                }
                            }
                            Stepper("Порций: \(servings)", value: $servings, in: 1...20)
                        }

                        if let initialRecipe {
                            Section("Выбранный рецепт") {
                                Button {
                                    Task {
                                        await onAdd(mealType, initialRecipe, servings)
                                        dismiss()
                                    }
                                } label: {
                                    Text("Добавить «\(initialRecipe.title)» в меню")
                                        .frame(maxWidth: .infinity)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(CoolinarTheme.olive)
                            }
                        }

                        Section(initialRecipe == nil ? "Выберите рецепт" : "Или выберите другой") {
                            ForEach(recipes) { recipe in
                                Button {
                                    Task {
                                        await onAdd(mealType, recipe, servings)
                                        dismiss()
                                    }
                                } label: {
                                    HStack {
                                        Text(recipe.title)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Text(recipe.category.localizedTitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(date.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}
