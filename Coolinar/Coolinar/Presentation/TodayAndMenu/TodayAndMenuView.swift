import SwiftUI

struct TodayAndMenuView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: TodayAndMenuViewModel
    @State private var isShowingSmartPlanner = false
    @State private var isShowingAddSlot = false
    @State private var isShowingProfile = false
    @State private var cookingSlotItem: MealSlotDisplayItem?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: TodayAndMenuViewModel(dependencies: dependencies))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !viewModel.preparedDishes.isEmpty {
                    preparedSection
                }

                calendarSection
                dayPlanSection
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Сегодня и Меню")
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
        .sheet(item: $cookingSlotItem) { item in
            CookBatchSheet(
                recipe: item.recipe,
                initialServings: item.slot.servings,
                productsByID: viewModel.productsByID,
                fridgeItems: viewModel.fridgeItems
            ) { servings in
                await viewModel.cookSlot(item, servings: servings)
            }
        }
    }

    // MARK: - Уже готово в холодильнике

    private var preparedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Уже готово в холодильнике")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(viewModel.preparedDishes) { item in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.recipeTitle)
                            .font(.headline)
                        Text("Осталось \(item.dish.remainingServings) из \(item.dish.cookedServings) порц.")
                            .font(.caption)
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                    Spacer()
                    Button {
                        Task { await viewModel.consumeOneServing(for: item) }
                    } label: {
                        Text("Съел 1 порц.")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CoolinarTheme.olive)
                }
                .coolinarCardStyle()
            }
        }
    }

    // MARK: - Календарь

    private var calendarSection: some View {
        VStack(spacing: 12) {
            HStack {
                Picker("Горизонт", selection: $viewModel.horizon) {
                    ForEach(PlannerHorizon.allCases) { h in
                        Text(h.rawValue).tag(h)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 200)

                Spacer()

                Text(viewModel.selectedDate.formatted(.dateTime.month(.wide).year()))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(viewModel.visibleDates, id: \.self) { date in
                    dayCell(date)
                }
            }
        }
        .coolinarCardStyle()
    }

    private func dayCell(_ date: Date) -> some View {
        let calendar = Calendar.current
        let isSelected = calendar.isDate(date, inSameDayAs: viewModel.selectedDate)
        let isToday = calendar.isDateInToday(date)
        let hasMeals = viewModel.datesWithMeals.contains(calendar.startOfDay(for: date))

        return Button {
            viewModel.selectedDate = calendar.startOfDay(for: date)
        } label: {
            VStack(spacing: 4) {
                if viewModel.horizon == .week {
                    Text(date.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption2)
                        .foregroundStyle(isSelected ? .white.opacity(0.9) : .secondary)
                }
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? .white : (isToday ? CoolinarTheme.olive : .primary))

                Circle()
                    .fill(hasMeals ? (isSelected ? Color.white : CoolinarTheme.olive) : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                isSelected ? CoolinarTheme.olive : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - План на выбранный день

    private var dayPlanSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("План на \(viewModel.selectedDate.formatted(.dateTime.day().month()))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            if viewModel.slotsForSelectedDate.isEmpty {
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
                ForEach(viewModel.slotsForSelectedDate) { item in
                    MealSlotCard(
                        item: item,
                        onCook: { cookingSlotItem = item },
                        onDelete: { Task { await viewModel.deleteSlot(id: item.id) } }
                    )
                }
            }
        }
    }
}

private struct MealSlotCard: View {
    let item: MealSlotDisplayItem
    let onCook: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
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

            HStack {
                Text(item.recipe.title)
                    .font(.headline)
                Spacer()
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            HStack {
                Text(item.availability.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(statusColor)

                Spacer()

                if case .readyInFridge = item.availability {
                    Text("Можно разогреть")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CoolinarTheme.olive)
                } else {
                    Button("Приготовить", action: onCook)
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                        .tint(CoolinarTheme.olive)
                }
            }
        }
        .coolinarCardStyle()
    }

    private var statusColor: Color {
        switch item.availability {
        case .readyInFridge: return CoolinarTheme.olive
        case .readyToCook: return CoolinarTheme.sage
        case .missingIngredients: return CoolinarTheme.warmAmber
        }
    }
}

private struct AddMealSlotSheet: View {
    @Environment(\.dismiss) private var dismiss

    let date: Date
    let recipes: [Recipe]
    let defaultServings: Int
    let onAdd: (MealType, Recipe, Int) async -> Void

    @State private var mealType: MealType = .dinner
    @State private var servings: Int

    init(date: Date, recipes: [Recipe], defaultServings: Int, onAdd: @escaping (MealType, Recipe, Int) async -> Void) {
        self.date = date
        self.recipes = recipes
        self.defaultServings = defaultServings
        self.onAdd = onAdd
        _servings = State(initialValue: defaultServings)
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

                        Section("Выберите рецепт") {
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
            .navigationTitle(date.formatted(.dateTime.day().month()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}
