import SwiftUI

private enum AddMealSlotMode: String, CaseIterable, Identifiable {
    case recipe = "Рецепт"
    case product = "Продукт"

    var id: String { rawValue }
}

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
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: TodayAndMenuViewModel
    @State private var recipesViewModel: RecipesViewModel
    @State private var isShowingProfile = false
    @State private var isShowingCookingSetup = false
    @State private var isShowingCalorieLimitEditor = false

    @State private var selectedDetailSlot: MealSlotDisplayItem?
    @State private var slotSheetRequest: SlotSheetRequest?
    @State private var editingServingsSlot: MealSlotDisplayItem?
    @State private var editingProductSlot: MealSlotDisplayItem?
    @State private var repeatingSlot: MealSlotDisplayItem?
    @State private var toastMessage: String?
    @State private var toastDismissTask: Task<Void, Never>?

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
        selectedDetailSlot == nil && !isShowingCookingSetup && !isShowingProfile
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                calendarSection
                daySummaryHeader
                dayMenuCard

                if viewModel.slotsForSelectedDate.isEmpty && viewModel.hasPreviousWeekSlots(around: viewModel.selectedDate) {
                    copyPreviousWeekBanner
                }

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
        .overlay(alignment: .bottom) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.82), in: Capsule())
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("menu.toastLabel")
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(isAtRoot ? .visible : .hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    isShowingProfile = true
                } label: {
                    CoolinarIconView(icon: .profile, size: CoolinarIconSize.toolbar)
                }
                .accessibilityIdentifier("menu.profileButton")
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
                        CoolinarIconView(icon: viewModel.isMonthExpanded ? .chevronUp : .chevronDown, size: CoolinarIconSize.micro)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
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
                    .foregroundStyle(.primary)
                }

                Menu {
                    Button {
                        copyPreviousWeekAction()
                    } label: {
                        Label("Скопировать прошлую неделю", image: CoolinarIcon.copy.rawValue)
                    }
                    .accessibilityIdentifier("menu.copyPrevWeekButton")

                    Divider()

                    Button {
                        withAnimation(.snappy) {
                            viewModel.shiftWeek(by: 1)
                        }
                    } label: {
                        Label("Следующая неделя", image: CoolinarIcon.chevronRight.rawValue)
                    }

                    Button {
                        withAnimation(.snappy) {
                            viewModel.shiftWeek(by: -1)
                        }
                    } label: {
                        Label("Прошлая неделя", image: CoolinarIcon.back.rawValue)
                    }
                } label: {
                    CoolinarIconView(icon: .ellipsis, size: CoolinarIconSize.toolbar)
                }
                .accessibilityIdentifier("menu.moreActionsButton")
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
            if let recipe = slotItem.recipe {
                RecipeDetailView(
                    recipe: recipe,
                    viewModel: recipesViewModel,
                    initialServings: slotItem.slot.servings,
                    onDidMutate: { await viewModel.load() }
                )
            }
        }
        .navigationDestination(isPresented: $isShowingCookingSetup) {
            CookingSetupView(viewModel: viewModel) {
                isShowingCookingSetup = false
            }
        }
        .navigationDestination(isPresented: $isShowingProfile) {
            ProfileSettingsView(dependencies: dependencies) {
                await viewModel.load()
            }
        }
        .sheet(isPresented: $isShowingCalorieLimitEditor) {
            DailyCalorieLimitEditorSheet(currentLimit: viewModel.settings.dailyCalorieLimit) { newLimit in
                Task {
                    await viewModel.setDailyCalorieLimit(newLimit)
                }
            }
        }
        .sheet(item: $slotSheetRequest) { request in
            Group {
                switch request {
                case .add(let mealType):
                    AddMealSlotSheet(
                        date: viewModel.selectedDate,
                        initialMealType: mealType,
                        initialServings: viewModel.settings.defaultServings,
                        initialMode: viewModel.allRecipes.isEmpty ? .product : .recipe,
                        allowAddAnother: true,
                        recipes: viewModel.allRecipes,
                        allProducts: viewModel.allProducts,
                        productsByID: viewModel.productsByID,
                        fridgeItems: viewModel.fridgeItems,
                        sheetTitle: "Добавить на \(mealType.localizedTitle.lowercased())",
                        onSelectRecipe: { chosenType, recipe, servings in
                            await viewModel.addSlot(
                                date: viewModel.selectedDate,
                                mealType: chosenType,
                                recipe: recipe,
                                servings: servings
                            )
                        },
                        onSelectProduct: { chosenType, product, quantity, unit, deductNow in
                            await viewModel.addProductSlot(
                                date: viewModel.selectedDate,
                                mealType: chosenType,
                                product: product,
                                quantity: quantity,
                                unit: unit,
                                deductFromFridgeNow: deductNow
                            )
                        }
                    )
                case .replace(let existing):
                    AddMealSlotSheet(
                        date: existing.slot.date,
                        initialMealType: existing.slot.mealType,
                        initialServings: existing.slot.servings,
                        initialMode: existing.isProductSlot ? .product : .recipe,
                        allowAddAnother: false,
                        recipes: viewModel.allRecipes,
                        allProducts: viewModel.allProducts,
                        productsByID: viewModel.productsByID,
                        fridgeItems: viewModel.fridgeItems,
                        sheetTitle: existing.isProductSlot ? "Заменить продукт" : "Заменить блюдо",
                        onSelectRecipe: { chosenType, recipe, servings in
                            await viewModel.replaceSlot(
                                existing.slot,
                                with: recipe,
                                mealType: chosenType,
                                servings: servings
                            )
                        },
                        onSelectProduct: { chosenType, product, quantity, unit, deductNow in
                            await viewModel.replaceSlotWithProduct(
                                existing.slot,
                                product: product,
                                quantity: quantity,
                                unit: unit,
                                mealType: chosenType,
                                deductFromFridgeNow: deductNow
                            )
                        }
                    )
                }
            }
            .id(request.id)
        }
        .sheet(item: $editingServingsSlot) { item in
            EditSlotServingsSheet(
                recipeTitle: item.title,
                initialServings: item.slot.servings
            ) { newServings in
                await viewModel.updateSlotServings(item.slot, servings: newServings)
            }
            .id(item.id)
        }
        .sheet(item: $editingProductSlot) { item in
            if let product = item.product, let qty = item.productQuantityInBaseUnit {
                EditProductSlotSheet(
                    product: product,
                    initialQuantityInBaseUnit: qty
                ) { newQty, unit in
                    await viewModel.updateProductSlotQuantity(
                        item.slot,
                        product: product,
                        quantity: newQty,
                        unit: unit
                    )
                }
                .id(item.id)
            }
        }
        .sheet(item: $repeatingSlot) { item in
            RepeatSlotSheet(
                item: item,
                existingSlots: viewModel.allSlots
            ) { weekdays in
                let count = await viewModel.repeatSlot(item.slot, onWeekdays: weekdays)
                if count > 0 {
                    showToast("Добавлено в меню: \(count)")
                } else {
                    showToast("На выбранные дни уже добавлено")
                }
            }
            .id(item.id)
        }
    }

    private func showToast(_ message: String) {
        toastDismissTask?.cancel()
        withAnimation(.snappy) {
            toastMessage = message
        }
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.0))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) {
                toastMessage = nil
            }
        }
    }

    private func copyPreviousWeekAction() {
        Task {
            let count = await viewModel.copyPreviousWeekMenu()
            if count > 0 {
                showToast("Скопировано с прошлой недели: \(count)")
            } else if viewModel.hasPreviousWeekSlots(around: viewModel.selectedDate) {
                showToast("Все блюда прошлой недели уже добавлены")
            } else {
                showToast("На прошлой неделе нет запланированных блюд")
            }
        }
    }

    private var copyPreviousWeekBanner: some View {
        Button {
            copyPreviousWeekAction()
        } label: {
            HStack(spacing: 10) {
                CoolinarIconView(icon: .copy, size: CoolinarIconSize.control)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Text("Скопировать прошлую неделю")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)

                Spacer()

                CoolinarIconView(icon: .chevronRight, size: CoolinarIconSize.micro)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                CoolinarTheme.neutralSoft.opacity(0.65),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("menu.copyPrevWeekBanner")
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
                    .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)

                Circle()
                    .fill(dotColor(for: indicator, isSelected: isSelected))
                    .frame(width: 4.5, height: 4.5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                isSelected
                    ? sectionAccent.accent
                    : (isToday ? CoolinarTheme.neutralSoft : Color.clear),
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
            return isSelected ? sectionAccent.foreground : CoolinarTheme.positive
        case .hasMissing:
            return isSelected ? sectionAccent.foreground.opacity(0.85) : CoolinarTheme.warning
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
                    .foregroundStyle(missingCount > 0 ? CoolinarTheme.warning : .secondary)
                    .accessibilityIdentifier("menu.daySummarySubtitle")
            }

            Spacer()

            if canStartCooking {
                Button {
                    isShowingCookingSetup = true
                } label: {
                    CoolinarLabel("Готовить", icon: .flame, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(sectionAccent.foreground)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(sectionAccent.accent, in: Capsule())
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
                Circle()
                    .fill(mealType.accentColor)
                    .frame(width: 8, height: 8)

                Text(mealType.localizedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("Не запланировано")
                    .font(.caption)
                    .foregroundStyle(.tertiary)

                Spacer()

                CoolinarIconView(icon: .plusCircle, size: CoolinarIconSize.toolbar)
                    .font(.body)
                    .foregroundStyle(mealType.accentColor.opacity(0.85))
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
            HStack(spacing: 6) {
                Circle()
                    .fill(mealType.accentColor)
                    .frame(width: 7, height: 7)

                Text(mealType.localizedTitle.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(mealType.accentColor)
                    .tracking(0.4)

                Spacer()

                Button {
                    slotSheetRequest = .add(mealType)
                } label: {
                    CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(mealType.accentColor)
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
                if item.isProductSlot {
                    editingProductSlot = item
                } else {
                    selectedDetailSlot = item
                }
            } label: {
                HStack(spacing: 10) {
                    if let recipe = item.recipe {
                        if let path = recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                            RecipeImageView(path: path, contentMode: .fill)
                                .frame(width: 42, height: 42)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        } else {
                            ZStack {
                                recipe.category.accentColor.opacity(0.12)
                                DishCategoryIllustration(category: recipe.category, isAccent: true)
                                    .scaleEffect(0.55)
                            }
                            .frame(width: 42, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    } else if let product = item.product {
                        ZStack {
                            CoolinarTheme.neutralSoft.opacity(0.6)
                            ProductIconView(
                                iconName: product.iconName,
                                category: product.category,
                                size: 30
                            )
                        }
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(item.availability == .cooked ? .secondary : .primary)
                            .strikethrough(item.availability == .cooked)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text(item.subtitleQuantityText)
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

                    compactStatusBadge(item.availability, isProductSlot: item.isProductSlot)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("menu.slot.\(item.title)")
            .accessibilityValue(item.availability.title)

            Menu {
                slotActionsMenu(for: item)
            } label: {
                CoolinarIconView(icon: .ellipsis, size: CoolinarIconSize.toolbar)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .accessibilityIdentifier("menu.slotMenu.\(item.title)")
        }
        .padding(.vertical, 3)
        .contextMenu {
            slotActionsMenu(for: item)
        }
    }

    @ViewBuilder
    private func slotActionsMenu(for item: MealSlotDisplayItem) -> some View {
        if item.isProductSlot {
            Button {
                Task { await viewModel.toggleSlotCooked(item) }
            } label: {
                Label(
                    item.slot.status.isCooked ? "Вернуть в план" : "Отметить съеденным",
                    image: item.slot.status.isCooked ? CoolinarIcon.undo.rawValue : CoolinarIcon.checkmarkCircle.rawValue
                )
            }

            Button {
                editingProductSlot = item
            } label: {
                Label("Изменить количество", image: CoolinarIcon.scale.rawValue)
            }

            Button {
                slotSheetRequest = .replace(item)
            } label: {
                Label("Заменить", image: CoolinarIcon.sync.rawValue)
            }

            Button {
                repeatingSlot = item
            } label: {
                Label("Повторить на дни…", image: CoolinarIcon.calendarAdd.rawValue)
            }
        } else {
            Button {
                Task { await viewModel.toggleSlotCooked(item) }
            } label: {
                Label(
                    item.slot.status.isCooked ? "Вернуть в план" : "Отметить приготовленным",
                    image: item.slot.status.isCooked ? CoolinarIcon.undo.rawValue : CoolinarIcon.checkmarkCircle.rawValue
                )
            }

            Button {
                editingServingsSlot = item
            } label: {
                Label("Изменить порции", image: CoolinarIcon.people.rawValue)
            }

            Button {
                slotSheetRequest = .replace(item)
            } label: {
                Label("Заменить блюдо", image: CoolinarIcon.sync.rawValue)
            }

            Button {
                repeatingSlot = item
            } label: {
                Label("Повторить на дни…", image: CoolinarIcon.calendarAdd.rawValue)
            }
        }

        Divider()

        Button(role: .destructive) {
            Task { await viewModel.deleteSlot(id: item.id) }
        } label: {
            Label("Удалить из меню", image: CoolinarIcon.trash.rawValue)
        }
    }

    @ViewBuilder
    private func compactStatusBadge(_ availability: MealSlotAvailabilityState, isProductSlot: Bool = false) -> some View {
        switch availability {
        case .cooked:
            CoolinarIconView(icon: .checkmarkCircle, size: CoolinarIconSize.control)
                .font(.subheadline)
                .foregroundStyle(CoolinarTheme.positive)
        case .readyToCook:
            Text("Есть")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CoolinarTheme.positive)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(CoolinarTheme.positive.opacity(0.14), in: Capsule())
        case .missingIngredients(let count):
            Text(isProductSlot ? "Нет" : "−\(count)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CoolinarTheme.warning)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(CoolinarTheme.warning.opacity(0.14), in: Capsule())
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
            compact: true,
            dailyCalorieLimit: viewModel.settings.dailyCalorieLimit
        )
        .contentShape(RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
        .onTapGesture {
            isShowingCalorieLimitEditor = true
        }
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
                                .foregroundStyle(item.isExpired ? CoolinarTheme.destructive : CoolinarTheme.warning)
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

// MARK: - Шторка выбора рецепта или продукта для слота меню

private struct AddMealSlotSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let date: Date
    let allowAddAnother: Bool
    let recipes: [Recipe]
    let allProducts: [Product]
    let productsByID: [UUID: Product]
    let fridgeItems: [FridgeItem]
    let sheetTitle: String
    let onSelectRecipe: (MealType, Recipe, Int) async -> Void
    let onSelectProduct: (MealType, Product, Double, MeasurementUnit, Bool) async -> Void

    @State private var addMode: AddMealSlotMode
    @State private var mealType: MealType
    @State private var servings: Int
    @State private var searchText = ""
    @State private var onlyReadyToCook = false
    @State private var onlyFavorites = false

    @State private var selectedProduct: Product?
    @State private var productQuantity: Double = 100
    @State private var productUnit: MeasurementUnit = .gram
    @State private var deductFromFridgeNow = false

    init(
        date: Date,
        initialMealType: MealType,
        initialServings: Int,
        initialMode: AddMealSlotMode = .recipe,
        allowAddAnother: Bool = true,
        recipes: [Recipe],
        allProducts: [Product],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        sheetTitle: String,
        onSelectRecipe: @escaping (MealType, Recipe, Int) async -> Void,
        onSelectProduct: @escaping (MealType, Product, Double, MeasurementUnit, Bool) async -> Void
    ) {
        self.date = date
        self.allowAddAnother = allowAddAnother
        self.recipes = recipes
        self.allProducts = allProducts
        self.productsByID = productsByID
        self.fridgeItems = fridgeItems
        self.sheetTitle = sheetTitle
        self.onSelectRecipe = onSelectRecipe
        self.onSelectProduct = onSelectProduct
        _addMode = State(initialValue: initialMode)
        _mealType = State(initialValue: initialMealType)
        _servings = State(initialValue: initialServings)
    }

    private var activeFridgeByProduct: [UUID: FridgeItem] {
        Dictionary(
            fridgeItems.filter { $0.deletedAt == nil && $0.quantityInBaseUnit > 0 }.map { ($0.productID, $0) },
            uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
        )
    }

    private var filteredRecipes: [RecipeDisplayItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return recipes
            .filter { $0.deletedAt == nil }
            .filter { q.isEmpty || $0.title.matchesCoolinarSearch(q) }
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

    private var filteredProducts: [Product] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return allProducts
            .filter { $0.deletedAt == nil }
            .filter {
                q.isEmpty ||
                $0.name.matchesCoolinarSearch(q) ||
                ($0.nameEn?.matchesCoolinarSearch(q) == true)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var inFridgeProducts: [Product] {
        let fridgeMap = activeFridgeByProduct
        return filteredProducts.filter { fridgeMap[$0.id] != nil }
    }

    private var catalogOnlyProducts: [Product] {
        let fridgeMap = activeFridgeByProduct
        return filteredProducts.filter { fridgeMap[$0.id] == nil }
    }

    var body: some View {
        NavigationStack {
            selectionList
                .navigationTitle(sheetTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Закрыть") {
                            dismiss()
                        }
                        .foregroundStyle(.primary)
                    }
                }
                .navigationDestination(item: $selectedProduct) { product in
                    productQuantityStep(for: product)
                }
        }
    }

    private var selectionList: some View {
        List {
            Section {
                Picker("Приём пищи", selection: $mealType) {
                    ForEach(MealType.allCases, id: \.self) { type in
                        Text(type.localizedTitle).tag(type)
                    }
                }

                Picker("Тип", selection: $addMode) {
                    ForEach(AddMealSlotMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("menu.addModePicker")

                if addMode == .recipe {
                    Stepper("Порций: \(servings)", value: $servings, in: 1...20)
                }
            }

            if addMode == .recipe {
                recipeSections
            } else {
                productSections
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(8)
        .searchable(text: $searchText, prompt: addMode == .recipe ? "Поиск рецепта..." : "Поиск продукта...")
    }

    @ViewBuilder
    private var recipeSections: some View {
        if recipes.isEmpty {
            Section {
                ContentUnavailableView {
                    VStack(spacing: 12) {
                        CoolinarIconView(icon: .tabRecipes, size: CoolinarIconSize.empty)
                            .foregroundStyle(.secondary)
                        Text("Нет рецептов")
                    }
                } description: {
                    Text("Переключитесь на «Продукт» сверху или добавьте рецепты на вкладке «Рецепты».")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .listRowBackground(Color.clear)
            }
        } else {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(title: "Могу сейчас", icon: .circle, activeIcon: .checkmarkCircle, isActive: onlyReadyToCook) {
                            onlyReadyToCook.toggle()
                        }
                        filterChip(title: "Избранное", icon: .heart, activeIcon: .heartFill, isActive: onlyFavorites) {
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
                                await onSelectRecipe(mealType, item.recipe, servings)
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
                                        CoolinarTheme.neutralSoft.opacity(0.6)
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
                                    .foregroundStyle(item.isReadyToCook ? CoolinarTheme.positive : CoolinarTheme.warning)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("menu.pickRecipe.\(item.recipe.title)")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var productSections: some View {
        let fridgeMap = activeFridgeByProduct
        let inFridge = inFridgeProducts
        let catalogOnly = catalogOnlyProducts

        if inFridge.isEmpty && catalogOnly.isEmpty {
            Section {
                Text("Ничего не найдено")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } else {
            if !inFridge.isEmpty {
                Section("В запасах") {
                    ForEach(inFridge) { product in
                        productRow(product, fridgeItem: fridgeMap[product.id])
                    }
                }
            }

            if !catalogOnly.isEmpty {
                Section("Весь каталог") {
                    ForEach(catalogOnly) { product in
                        productRow(product, fridgeItem: nil)
                    }
                }
            }
        }
    }

    private func productRow(_ product: Product, fridgeItem: FridgeItem?) -> some View {
        Button {
            selectProduct(product, isInFridge: fridgeItem != nil)
        } label: {
            HStack(spacing: 12) {
                ProductIconView(
                    iconName: product.iconName,
                    category: product.category,
                    size: 32
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(product.name)
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text(product.category.localizedTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let fridgeItem {
                    Text(UnitConverter.formatBaseQuantity(fridgeItem.quantityInBaseUnit, baseUnit: product.baseUnit))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CoolinarTheme.positive)
                } else {
                    Text(product.baseUnit.localizedShortTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("menu.pickProduct.\(product.name)")
    }

    private func selectProduct(_ product: Product, isInFridge: Bool) {
        switch product.baseUnit {
        case .gram:
            if let pkg = product.packageUnit, (product.gramsPerPackage ?? 0) > 0 {
                productUnit = pkg
                productQuantity = 1
            } else {
                productUnit = .gram
                productQuantity = 100
            }
        case .milliliter:
            productUnit = .milliliter
            productQuantity = 200
        case .piece:
            productUnit = .piece
            productQuantity = 1
        }
        deductFromFridgeNow = isInFridge && Calendar.current.isDateInToday(date)
        selectedProduct = product
    }

    private func availableUnits(for product: Product) -> [MeasurementUnit] {
        switch product.baseUnit {
        case .gram:
            if let pkg = product.packageUnit, (product.gramsPerPackage ?? 0) > 0 {
                return [pkg, .gram, .kilogram]
            }
            return [.gram, .kilogram]
        case .milliliter:
            return [.milliliter, .liter]
        case .piece:
            return [.piece]
        }
    }

    private func stepAmount(for unit: MeasurementUnit) -> Double {
        switch unit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.1
        case .can, .pack, .bunch: return 0.5
        case .piece: return 1
        default: return 1
        }
    }

    private func productQuantityStep(for product: Product) -> some View {
        let fridgeItem = activeFridgeByProduct[product.id]
        let units = availableUnits(for: product)
        let step = stepAmount(for: productUnit)
        let qtyInBase = UnitConverter.toBaseUnit(
            quantity: productQuantity,
            from: productUnit,
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? 0
        let previewMacros = NutritionEngine.estimateProductNutrition(
            product: product,
            quantityInBaseUnit: qtyInBase
        )

        return ProductHeroShellView(product: product, showBackButton: true) { _ in
            if let fridgeItem {
                Text("В запасах: \(UnitConverter.formatBaseQuantity(fridgeItem.quantityInBaseUnit, baseUnit: product.baseUnit))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CoolinarTheme.positive)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(CoolinarTheme.positive.opacity(0.14), in: Capsule())
            } else {
                Text("Нет в запасах")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(CoolinarTheme.warning)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(CoolinarTheme.warning.opacity(0.14), in: Capsule())
            }
        } content: { palette, progress, scrollProxy in
            VStack(spacing: 14) {
                Text("Количество")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 20) {
                    Button {
                        productQuantity = max(step, ((productQuantity - step) * 100).rounded() / 100)
                    } label: {
                        CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                            .font(.title3.weight(.semibold))
                            .frame(width: 48, height: 48)
                            .background(CoolinarTheme.neutralSoft, in: Circle())
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    VStack(spacing: 2) {
                        TextField("0", value: $productQuantity, format: .number.precision(.fractionLength(0...2)))
                            .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                            .multilineTextAlignment(.center)
                            .keyboardType(.decimalPad)
                            .frame(minWidth: 90)
                        Text(productUnit.localizedShortTitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        productQuantity = ((productQuantity + step) * 100).rounded() / 100
                    } label: {
                        CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                            .font(.title3.weight(.semibold))
                            .frame(width: 48, height: 48)
                            .background(palette.accent, in: Circle())
                            .foregroundStyle(palette.accentForeground)
                    }
                    .buttonStyle(.plain)
                }

                if units.count > 1 {
                    Picker("Единица", selection: $productUnit) {
                        ForEach(units, id: \.self) { unit in
                            Text(unit.localizedShortTitle).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: productUnit) { oldUnit, newUnit in
                        if let inBase = UnitConverter.toBaseUnit(
                            quantity: productQuantity,
                            from: oldUnit,
                            expectedBaseUnit: product.baseUnit,
                            gramsPerPiece: product.gramsPerPiece,
                            gramsPerPackage: product.gramsPerPackage
                        ),
                           let converted = UnitConverter.fromBaseUnit(
                            quantity: inBase,
                            baseUnit: product.baseUnit,
                            to: newUnit,
                            gramsPerPiece: product.gramsPerPiece,
                            gramsPerPackage: product.gramsPerPackage
                           ) {
                            productQuantity = (converted * 100).rounded() / 100
                        }
                    }
                }
            }
            .coolinarCardStyle()

            VStack(spacing: 10) {
                Button {
                    let shouldDeduct = fridgeItem != nil && deductFromFridgeNow
                    Task {
                        await onSelectProduct(mealType, product, productQuantity, productUnit, shouldDeduct)
                        dismiss()
                    }
                } label: {
                    Text("Добавить")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(palette.accentForeground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(palette.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(productQuantity <= 0)
                .opacity(productQuantity <= 0 ? 0.5 : 1)
                .accessibilityIdentifier("menu.productSlot.addButton")

                if allowAddAnother {
                    Button {
                        let shouldDeduct = fridgeItem != nil && deductFromFridgeNow
                        Task {
                            await onSelectProduct(mealType, product, productQuantity, productUnit, shouldDeduct)
                            selectedProduct = nil
                            searchText = ""
                        }
                    } label: {
                        Text("Добавить и выбрать ещё")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(CoolinarTheme.neutralSoft, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(productQuantity <= 0)
                    .opacity(productQuantity <= 0 ? 0.5 : 1)
                    .accessibilityIdentifier("menu.productSlot.addMoreButton")
                }
            }

            if (previewMacros != nil || fridgeItem != nil) && progress < 0.35 {
                Button {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                        scrollProxy.scrollTo("productHero.cardTop", anchor: .top)
                    }
                } label: {
                    HStack(spacing: 5) {
                        CoolinarIconView(icon: .chevronUp, size: CoolinarIconSize.micro)
                        Text(fridgeItem != nil ? "Списание и КБЖУ порции" : "КБЖУ порции")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .opacity(Double(max(0, 1 - progress * 3.2)))
            }

            if fridgeItem != nil {
                Toggle("Сразу списать из запасов", isOn: $deductFromFridgeNow)
                    .font(.subheadline.weight(.medium))
                    .toggleStyle(SwitchToggleStyle(tint: palette.accent))
                    .coolinarCardStyle()
            }

            if let previewMacros {
                NutritionSummaryCard(
                    title: "КБЖУ порции",
                    macros: previewMacros,
                    compact: true
                )
            }
        }
        .coolinarKeyboardDismissable()
    }

    private func filterChip(title: String, icon: CoolinarIcon, activeIcon: CoolinarIcon, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            CoolinarLabel(title, icon: isActive ? activeIcon : icon, size: CoolinarIconSize.inline)
                .font(.subheadline.weight(isActive ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isActive ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Шторка изменения количества продукта в слоте меню

private struct EditProductSlotSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let product: Product
    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    let onSave: (Double, MeasurementUnit) async -> Void

    init(
        product: Product,
        initialQuantityInBaseUnit: Double,
        onSave: @escaping (Double, MeasurementUnit) async -> Void
    ) {
        self.product = product
        self.onSave = onSave
        let initialUnit: MeasurementUnit = switch product.baseUnit {
        case .gram:
            if let pkg = product.packageUnit, (product.gramsPerPackage ?? 0) > 0 {
                pkg
            } else {
                initialQuantityInBaseUnit >= 1000 ? .kilogram : .gram
            }
        case .milliliter: initialQuantityInBaseUnit >= 1000 ? .liter : .milliliter
        case .piece: .piece
        }
        let converted = UnitConverter.fromBaseUnit(
            quantity: initialQuantityInBaseUnit,
            baseUnit: product.baseUnit,
            to: initialUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? initialQuantityInBaseUnit
        _selectedUnit = State(initialValue: initialUnit)
        _quantityValue = State(initialValue: converted)
    }

    private var availableUnits: [MeasurementUnit] {
        switch product.baseUnit {
        case .gram:
            if let pkg = product.packageUnit, (product.gramsPerPackage ?? 0) > 0 {
                return [pkg, .gram, .kilogram]
            }
            return [.gram, .kilogram]
        case .milliliter:
            return [.milliliter, .liter]
        case .piece:
            return [.piece]
        }
    }

    private var stepAmount: Double {
        switch selectedUnit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.1
        case .can, .pack, .bunch: return 0.5
        case .piece: return 1
        default: return 1
        }
    }

    var body: some View {
        let qtyInBase = UnitConverter.toBaseUnit(
            quantity: quantityValue,
            from: selectedUnit,
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? 0
        let previewMacros = NutritionEngine.estimateProductNutrition(
            product: product,
            quantityInBaseUnit: qtyInBase
        )

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        ProductIconView(iconName: product.iconName, category: product.category, size: 68)
                        Text(product.name)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                    }

                    VStack(spacing: 14) {
                        HStack(spacing: 20) {
                            Button {
                                quantityValue = max(stepAmount, ((quantityValue - stepAmount) * 100).rounded() / 100)
                            } label: {
                                CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 44, height: 44)
                                    .background(CoolinarTheme.neutralSoft, in: Circle())
                                    .foregroundStyle(.primary)
                            }
                            .buttonStyle(.plain)

                            VStack(spacing: 2) {
                                TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                    .font(.system(size: 32, weight: .bold))
                                    .multilineTextAlignment(.center)
                                    .keyboardType(.decimalPad)
                                    .frame(minWidth: 84)
                                Text(selectedUnit.localizedShortTitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Button {
                                quantityValue = ((quantityValue + stepAmount) * 100).rounded() / 100
                            } label: {
                                CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 44, height: 44)
                                    .background(sectionAccent.accent, in: Circle())
                                    .foregroundStyle(sectionAccent.foreground)
                            }
                            .buttonStyle(.plain)
                        }

                        if availableUnits.count > 1 {
                            Picker("Единица", selection: $selectedUnit) {
                                ForEach(availableUnits, id: \.self) { unit in
                                    Text(unit.localizedShortTitle).tag(unit)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: selectedUnit) { oldUnit, newUnit in
                                if let inBase = UnitConverter.toBaseUnit(
                                    quantity: quantityValue,
                                    from: oldUnit,
                                    expectedBaseUnit: product.baseUnit,
                                    gramsPerPiece: product.gramsPerPiece,
                                    gramsPerPackage: product.gramsPerPackage
                                ),
                                   let converted = UnitConverter.fromBaseUnit(
                                    quantity: inBase,
                                    baseUnit: product.baseUnit,
                                    to: newUnit,
                                    gramsPerPiece: product.gramsPerPiece,
                                    gramsPerPackage: product.gramsPerPackage
                                   ) {
                                    quantityValue = (converted * 100).rounded() / 100
                                }
                            }
                        }
                    }
                    .coolinarCardStyle()

                    if let previewMacros {
                        NutritionSummaryCard(
                            title: "КБЖУ порции",
                            macros: previewMacros,
                            compact: true
                        )
                    }

                    Button {
                        Task {
                            await onSave(quantityValue, selectedUnit)
                            dismiss()
                        }
                    } label: {
                        Text("Сохранить")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(sectionAccent.foreground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(sectionAccent.accent)
                    .disabled(quantityValue <= 0)
                }
                .padding()
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Количество")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Шторка изменения количества порций слота

private struct EditSlotServingsSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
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
                        CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                            .font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(CoolinarTheme.neutralSoft, in: Circle())
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    Text("\(servings) порц.")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .frame(minWidth: 90)

                    Button {
                        servings = min(20, servings + 1)
                    } label: {
                        CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                            .font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(sectionAccent.accent, in: Circle())
                            .foregroundStyle(sectionAccent.foreground)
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
                        .foregroundStyle(sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(sectionAccent.accent, in: Capsule())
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

// MARK: - Шторка повторения слота на выбранные дни недели

private struct RepeatSlotSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let item: MealSlotDisplayItem
    let existingSlots: [MealSlot]
    let onConfirm: (Set<Int>) async -> Void

    @State private var selectedWeekdays: Set<Int> = [1, 2, 3, 4, 5]

    private let weekdayItems: [(iso: Int, short: String)] = [
        (1, "Пн"), (2, "Вт"), (3, "Ср"), (4, "Чт"), (5, "Пт"), (6, "Сб"), (7, "Вс")
    ]

    private var previewNewCount: Int {
        let dates = MenuTemplateEngine.weekDates(for: selectedWeekdays, around: item.slot.date)
        return MenuTemplateEngine.repeatSlot(item.slot, on: dates, existingSlots: existingSlots).count
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text(item.title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    Text("\(item.slot.mealType.localizedTitle) · \(item.subtitleQuantityText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)

                HStack(spacing: 8) {
                    presetButton("Будни (Пн–Пт)", days: [1, 2, 3, 4, 5], identifier: "menu.repeat.weekdaysPreset")
                    presetButton("Вся неделя", days: [1, 2, 3, 4, 5, 6, 7], identifier: "menu.repeat.allWeekPreset")
                    presetButton("Через день", days: [1, 3, 5, 7], identifier: "menu.repeat.everyOtherDayPreset")
                }
                .padding(.horizontal)

                HStack(spacing: 6) {
                    ForEach(weekdayItems, id: \.iso) { day in
                        let isSelected = selectedWeekdays.contains(day.iso)
                        Button {
                            if isSelected {
                                selectedWeekdays.remove(day.iso)
                            } else {
                                selectedWeekdays.insert(day.iso)
                            }
                        } label: {
                            Text(day.short)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 42)
                                .background(
                                    isSelected ? sectionAccent.accent : CoolinarTheme.cardSurface,
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                Text(previewLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button {
                    let chosen = selectedWeekdays
                    Task {
                        await onConfirm(chosen)
                        dismiss()
                    }
                } label: {
                    Text("Повторить")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(selectedWeekdays.isEmpty ? .white : sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            selectedWeekdays.isEmpty ? Color.secondary.opacity(0.4) : sectionAccent.accent,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .disabled(selectedWeekdays.isEmpty)
                .padding(.horizontal)
                .accessibilityIdentifier("menu.repeat.confirmButton")
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Повторить на дни")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.height(340)])
    }

    private var previewLabel: String {
        if selectedWeekdays.isEmpty {
            return "Выберите хотя бы один день"
        }
        if previewNewCount == 0 {
            return "На выбранные дни этот пункт уже добавлен"
        }
        return "Будет добавлено новых записей: \(previewNewCount)"
    }

    private func presetButton(_ title: String, days: Set<Int>, identifier: String) -> some View {
        let isActive = selectedWeekdays == days
        return Button {
            selectedWeekdays = days
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    isActive ? sectionAccent.accent : CoolinarTheme.neutralSoft,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
