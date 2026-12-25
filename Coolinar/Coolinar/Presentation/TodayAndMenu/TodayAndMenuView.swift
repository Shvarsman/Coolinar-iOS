import SwiftUI

private enum SlotSheetRequest: Identifiable {
    case add(MealType)
    case replace(MealSlotDisplayItem)

    var id: String {
        switch self {
        case .add(let type): return "add_\(type.rawValue)"
        case .replace(let item): return "replace_\(item.id)"
        }
    }
}

struct TodayAndMenuView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: TodayAndMenuViewModel
    @State private var recipesViewModel: RecipesViewModel
    @State private var isShowingSmartPlanner = false
    @State private var isShowingProfile = false
    @State private var isShowingCookingSetup = false

    @State private var selectedDetailSlot: MealSlotDisplayItem?
    @State private var slotSheetRequest: SlotSheetRequest?
    @State private var editingServingsSlot: MealSlotDisplayItem?

    private let ruLocale = Locale(identifier: "ru_RU")
    private let weekdayHeaders = ["П", "В", "С", "Ч", "П", "С", "В"]

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: TodayAndMenuViewModel(dependencies: dependencies))
        _recipesViewModel = State(initialValue: RecipesViewModel(dependencies: dependencies))
    }

    private var canStartCooking: Bool {
        !viewModel.pendingSlotsForCooking.isEmpty || !viewModel.readyToCookRecipes.isEmpty
    }

    private var isAtRoot: Bool {
        selectedDetailSlot == nil && !isShowingCookingSetup
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                calendarSection
                daySummaryHeader
                dayMenuCard

                if !viewModel.slotsForSelectedDate.isEmpty && viewModel.dayNutritionSummary.hasData {
                    dayNutritionCard
                }

                if !viewModel.expiringSoonItems.isEmpty {
                    expiringSection
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(isAtRoot ? .visible : .hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    isShowingProfile = true
                } label: {
                    Image(systemName: "person.crop.circle")
                }
            }

            ToolbarItem(placement: .principal) {
                let monthTitle = viewModel.selectedDate
                    .formatted(.dateTime.month(.wide).year().locale(ruLocale))
                    .capitalized
                Button {
                    withAnimation(.snappy) {
                        viewModel.isMonthExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(monthTitle)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Image(systemName: viewModel.isMonthExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                }
                .buttonStyle(.plain)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if !Calendar.current.isDateInToday(viewModel.selectedDate) {
                    Button("Сегодня") {
                        withAnimation(.snappy) {
                            viewModel.jumpToToday()
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(CoolinarTheme.olive)
                }

                Button {
                    isShowingSmartPlanner = true
                } label: {
                    Image(systemName: "sparkles")
                }
            }
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task {
                await viewModel.load()
                await recipesViewModel.load()
            }
        }
        .navigationDestination(item: $selectedDetailSlot) { slotItem in
            RecipeDetailView(
                recipe: slotItem.recipe,
                viewModel: recipesViewModel,
                initialServings: slotItem.slot.servings,
                onDidMutate: { await viewModel.load() }
            )
        }
        .navigationDestination(isPresented: $isShowingCookingSetup) {
            CookingSetupView(viewModel: viewModel) {
                isShowingCookingSetup = false
            }
        }
        .sheet(isPresented: $isShowingProfile) {
            ProfileSettingsView(dependencies: dependencies) {
                await viewModel.load()
            }
        }
        .sheet(isPresented: $isShowingSmartPlanner) {
            SmartPlannerSheet(
                recipes: viewModel.allRecipes,
                recipesByID: viewModel.recipesByID,
                defaultServings: viewModel.settings.defaultServings,
                initialMealTypes: viewModel.settings.enabledMealTypes,
                onGenerate: { days, types, servings, mode in
                    viewModel.generateDraftPlan(daysCount: days, mealTypes: types, servings: servings, mode: mode)
                },
                onApply: { slots in
                    await viewModel.applyDraftPlan(slots)
                }
            )
        }
        .sheet(item: $slotSheetRequest) { request in
            Group {
                switch request {
                case .add(let mealType):
                    AddMealSlotSheet(
                        date: viewModel.selectedDate,
                        initialMealType: mealType,
                        initialServings: viewModel.settings.defaultServings,
                        recipes: viewModel.allRecipes,
                        productsByID: viewModel.productsByID,
                        fridgeItems: viewModel.fridgeItems,
                        sheetTitle: "Добавить на \(mealType.localizedTitle.lowercased())"
                    ) { chosenType, recipe, servings in
                        await viewModel.addSlot(
                            date: viewModel.selectedDate,
                            mealType: chosenType,
                            recipe: recipe,
                            servings: servings
                        )
                    }
                case .replace(let existing):
                    AddMealSlotSheet(
                        date: existing.slot.date,
                        initialMealType: existing.slot.mealType,
                        initialServings: existing.slot.servings,
                        recipes: viewModel.allRecipes,
                        productsByID: viewModel.productsByID,
                        fridgeItems: viewModel.fridgeItems,
                        sheetTitle: "Заменить блюдо"
                    ) { chosenType, recipe, servings in
                        await viewModel.replaceSlot(
                            existing.slot,
                            with: recipe,
                            mealType: chosenType,
                            servings: servings
                        )
                    }
                }
            }
            .id(request.id)
        }
        .sheet(item: $editingServingsSlot) { item in
            EditSlotServingsSheet(
                recipeTitle: item.recipe.title,
                initialServings: item.slot.servings
            ) { newServings in
                await viewModel.updateSlotServings(item.slot, servings: newServings)
            }
            .id(item.id)
        }
    }

    // MARK: - Компактный календарь со свайпом

    private var calendarSection: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        return VStack(spacing: 8) {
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
                                .frame(height: 36)
                        }
                    }
                } else {
                    ForEach(viewModel.visibleWeekDates, id: \.self) { date in
                        dayCell(date)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(CoolinarTheme.cardSurface, in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 28, coordinateSpace: .local)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    let delta = value.translation.width < 0 ? 1 : -1
                    withAnimation(.snappy) {
                        if viewModel.isMonthExpanded {
                            viewModel.shiftMonth(by: delta)
                        } else {
                            viewModel.shiftWeek(by: delta)
                        }
                    }
                }
        )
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
            VStack(spacing: 3) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(isSelected || isToday ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(isSelected ? .white : (isToday ? CoolinarTheme.olive : .primary))

                Circle()
                    .fill(dotColor(for: indicator, isSelected: isSelected))
                    .frame(width: 4.5, height: 4.5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                isSelected
                    ? CoolinarTheme.olive
                    : (isToday ? CoolinarTheme.olive.opacity(0.10) : Color.clear),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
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

    // MARK: - Информационная строка дня

    private var daySummaryHeader: some View {
        let daySlots = viewModel.slotsForSelectedDate
        let cookedCount = daySlots.filter { $0.slot.status.isCooked }.count
        let missingCount = daySlots.filter {
            if case .missingIngredients = $0.availability { return true }
            return false
        }.count

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.selectedDate.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale)))
                    .font(.headline)

                Text(daySummarySubtitle(total: daySlots.count, cooked: cookedCount, missing: missingCount))
                    .font(.caption)
                    .foregroundStyle(missingCount > 0 ? CoolinarTheme.warmAmber : .secondary)
                    .accessibilityIdentifier("menu.daySummarySubtitle")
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
                .accessibilityIdentifier("menu.cookButton")
            }
        }
        .padding(.horizontal, 2)
    }

    private func daySummarySubtitle(total: Int, cooked: Int, missing: Int) -> String {
        if total == 0 {
            return "На день ничего не запланировано"
        }
        if missing > 0 {
            return "Готово \(cooked) из \(total) · Не хватает продуктов"
        }
        return "Готово \(cooked) из \(total)"
    }

    // MARK: - Единая компактная карточка меню дня (Вариант 1)

    private var dayMenuCard: some View {
        let mealTypes = viewModel.displayedMealTypes(for: viewModel.selectedDate)

        return VStack(spacing: 0) {
            ForEach(Array(mealTypes.enumerated()), id: \.element) { idx, mealType in
                let slots = viewModel.slots(for: mealType, on: viewModel.selectedDate)

                if slots.isEmpty {
                    emptyMealRow(mealType: mealType)
                } else {
                    filledMealGroup(mealType: mealType, slots: slots)
                }

                if idx < mealTypes.count - 1 {
                    Divider()
                        .padding(.horizontal, 14)
                }
            }
        }
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private func emptyMealRow(mealType: MealType) -> some View {
        Button {
            slotSheetRequest = .add(mealType)
        } label: {
            HStack(spacing: 10) {
                Text(mealType.localizedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("Не запланировано")
                    .font(.caption)
                    .foregroundStyle(.tertiary)

                Spacer()

                Image(systemName: "plus.circle.fill")
                    .font(.body)
                    .foregroundStyle(CoolinarTheme.olive.opacity(0.85))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("menu.emptySlot.\(mealType.rawValue)")
    }

    private func filledMealGroup(mealType: MealType, slots: [MealSlotDisplayItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(mealType.localizedTitle.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.4)

                Spacer()

                Button {
                    slotSheetRequest = .add(mealType)
                } label: {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CoolinarTheme.olive)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }

            ForEach(slots) { item in
                compactMealSlotRow(item)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func compactMealSlotRow(_ item: MealSlotDisplayItem) -> some View {
        HStack(spacing: 10) {
            Button {
                selectedDetailSlot = item
            } label: {
                HStack(spacing: 10) {
                    if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                        RecipeImageView(path: path, contentMode: .fill)
                            .frame(width: 42, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        ZStack {
                            CoolinarTheme.olive.opacity(0.10)
                            DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                                .scaleEffect(0.55)
                        }
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.recipe.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(item.availability == .cooked ? .secondary : .primary)
                            .strikethrough(item.availability == .cooked)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text("\(item.slot.servings) порц.")
                            if let kcal = item.caloriesPerServing, kcal > 0 {
                                Text("• \(kcal) ккал")
                            }
                            if let cost = item.estimatedCost, cost > 0 {
                                Text("• ~\(Int(cost.rounded())) \(CoolinarCurrency.currentSymbol)")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 4)

                    compactStatusBadge(item.availability)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                slotActionsMenu(for: item)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
        }
        .padding(.vertical, 3)
        .contextMenu {
            slotActionsMenu(for: item)
        }
    }

    @ViewBuilder
    private func slotActionsMenu(for item: MealSlotDisplayItem) -> some View {
        Button {
            Task { await viewModel.toggleSlotCooked(item) }
        } label: {
            Label(
                item.slot.status.isCooked ? "Вернуть в план" : "Отметить приготовленным",
                systemImage: item.slot.status.isCooked ? "arrow.uturn.backward" : "checkmark.circle"
            )
        }

        Button {
            editingServingsSlot = item
        } label: {
            Label("Изменить порции", systemImage: "person.2")
        }

        Button {
            slotSheetRequest = .replace(item)
        } label: {
            Label("Заменить блюдо", systemImage: "arrow.triangle.2.circlepath")
        }

        Divider()

        Button(role: .destructive) {
            Task { await viewModel.deleteSlot(id: item.id) }
        } label: {
            Label("Удалить из меню", systemImage: "trash")
        }
    }

    @ViewBuilder
    private func compactStatusBadge(_ availability: MealSlotAvailabilityState) -> some View {
        switch availability {
        case .cooked:
            Image(systemName: "checkmark.circle.fill")
                .font(.subheadline)
                .foregroundStyle(CoolinarTheme.olive)
        case .readyToCook:
            Text("Есть")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CoolinarTheme.sage)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(CoolinarTheme.sage.opacity(0.14), in: Capsule())
        case .missingIngredients(let count):
            Text("−\(count)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CoolinarTheme.warmAmber)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(CoolinarTheme.warmAmber.opacity(0.14), in: Capsule())
        }
    }

    // MARK: - Сводка КБЖУ дня

    private var dayNutritionCard: some View {
        let summary = viewModel.dayNutritionSummary
        let subtitle: String? = {
            if summary.hasMultiServingSlots {
                return "На 1 порцию каждого блюда · всего \(NutritionFormatter.kcal(summary.totalPlanned.calories)) ккал"
            }
            if summary.coveredSlotsCount < summary.totalSlotsCount {
                return "Учтено \(summary.coveredSlotsCount) из \(summary.totalSlotsCount) блюд"
            }
            return nil
        }()

        return NutritionSummaryCard(
            title: "КБЖУ дня",
            subtitle: subtitle,
            macros: summary.perServingSum,
            compact: true
        )
        .accessibilityIdentifier("menu.dayNutritionCard")
    }

    // MARK: - Компактная лента скоропортящихся продуктов

    private var expiringSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Скоро истекает срок")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 2)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(viewModel.expiringSoonItems) { item in
                        HStack(spacing: 6) {
                            ProductIconView(
                                iconName: item.product.iconName,
                                category: item.product.category,
                                size: 22
                            )

                            Text(item.product.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)

                            Text(expiryBadgeText(daysLeft: item.daysLeft))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(item.isExpired ? .red : CoolinarTheme.warmAmber)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            CoolinarTheme.cardSurface,
                            in: Capsule()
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
}

// MARK: - Шторка выбора рецепта для слота меню

private struct AddMealSlotSheet: View {
    @Environment(\.dismiss) private var dismiss

    let date: Date
    let recipes: [Recipe]
    let productsByID: [UUID: Product]
    let fridgeItems: [FridgeItem]
    let sheetTitle: String
    let onSelect: (MealType, Recipe, Int) async -> Void

    @State private var mealType: MealType
    @State private var servings: Int
    @State private var searchText = ""
    @State private var onlyReadyToCook = false
    @State private var onlyFavorites = false

    init(
        date: Date,
        initialMealType: MealType,
        initialServings: Int,
        recipes: [Recipe],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        sheetTitle: String,
        onSelect: @escaping (MealType, Recipe, Int) async -> Void
    ) {
        self.date = date
        self.recipes = recipes
        self.productsByID = productsByID
        self.fridgeItems = fridgeItems
        self.sheetTitle = sheetTitle
        self.onSelect = onSelect
        _mealType = State(initialValue: initialMealType)
        _servings = State(initialValue: initialServings)
    }

    private var filteredRecipes: [RecipeDisplayItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return recipes
            .filter { $0.deletedAt == nil }
            .filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) }
            .filter { !onlyFavorites || $0.isFavorite }
            .map { recipe in
                let estimate = CostAndDeductionEngine.estimateRecipeCost(
                    recipe: recipe,
                    servings: servings,
                    productsByID: productsByID,
                    fridgeItems: fridgeItems
                )
                return RecipeDisplayItem(recipe: recipe, estimate: estimate)
            }
            .filter { !onlyReadyToCook || $0.isReadyToCook }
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
                    List {
                        Section {
                            Picker("Приём пищи", selection: $mealType) {
                                ForEach(MealType.allCases, id: \.self) { type in
                                    Text(type.localizedTitle).tag(type)
                                }
                            }
                            Stepper("Порций: \(servings)", value: $servings, in: 1...20)
                        }

                        Section {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    filterChip(title: "Могу сейчас", systemImage: "checkmark.circle", isActive: onlyReadyToCook) {
                                        onlyReadyToCook.toggle()
                                    }
                                    filterChip(title: "Избранное", systemImage: "heart", isActive: onlyFavorites) {
                                        onlyFavorites.toggle()
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 4)
                            }
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }

                        Section("Рецепты") {
                            if filteredRecipes.isEmpty {
                                Text("Ничего не найдено")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(filteredRecipes) { item in
                                    Button {
                                        Task {
                                            await onSelect(mealType, item.recipe, servings)
                                            dismiss()
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                                                RecipeImageView(path: path, contentMode: .fill)
                                                    .frame(width: 36, height: 36)
                                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            } else {
                                                ZStack {
                                                    CoolinarTheme.olive.opacity(0.10)
                                                    DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                                                        .scaleEffect(0.48)
                                                }
                                                .frame(width: 36, height: 36)
                                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            }

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.recipe.title)
                                                    .font(.body)
                                                    .foregroundStyle(.primary)
                                                Text(item.recipe.category.localizedTitle)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }

                                            Spacer()

                                            Text(item.isReadyToCook ? "Продукты есть" : item.availabilityText)
                                                .font(.caption.weight(.medium))
                                                .foregroundStyle(item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("menu.pickRecipe.\(item.recipe.title)")
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .listSectionSpacing(8)
                    .searchable(text: $searchText, prompt: "Поиск рецепта...")
                }
            }
            .navigationTitle(sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
    }

    private func filterChip(title: String, systemImage: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: isActive ? "\(systemImage).fill" : systemImage)
                .font(.subheadline.weight(isActive ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isActive ? CoolinarTheme.olive : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isActive ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Шторка изменения количества порций слота

private struct EditSlotServingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    let recipeTitle: String
    @State private var servings: Int
    let onSave: (Int) async -> Void

    init(recipeTitle: String, initialServings: Int, onSave: @escaping (Int) async -> Void) {
        self.recipeTitle = recipeTitle
        _servings = State(initialValue: initialServings)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text(recipeTitle)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                HStack(spacing: 24) {
                    Button {
                        servings = max(1, servings - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(CoolinarTheme.olive.opacity(0.12), in: Circle())
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                    .buttonStyle(.plain)

                    Text("\(servings) порц.")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .frame(minWidth: 90)

                    Button {
                        servings = min(20, servings + 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(CoolinarTheme.olive, in: Circle())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    Task {
                        await onSave(servings)
                        dismiss()
                    }
                } label: {
                    Text("Сохранить")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(CoolinarTheme.olive, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal)
            }
            .padding(.top, 12)
            .navigationTitle("Порции")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.height(240)])
    }
}
