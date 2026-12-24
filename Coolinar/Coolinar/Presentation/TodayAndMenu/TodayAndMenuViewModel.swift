import Foundation
import Observation

enum DayMenuIndicator: Equatable {
    case none
    case allReady
    case hasMissing
}

enum MealSlotAvailabilityState: Equatable, Hashable {
    case cooked
    case readyToCook
    case missingIngredients(count: Int)

    var title: String {
        switch self {
        case .cooked:
            return "Приготовлено"
        case .readyToCook:
            return "Продукты есть"
        case .missingIngredients(let count):
            return "Не хватает: \(count)"
        }
    }
}

struct MealSlotDisplayItem: Identifiable, Equatable, Hashable {
    let slot: MealSlot
    let recipe: Recipe
    let availability: MealSlotAvailabilityState
    let estimatedCost: Double?
    let caloriesPerServing: Int?

    var id: UUID { slot.id }
}

struct ExpiringFridgeDisplayItem: Identifiable, Equatable {
    let fridgeItem: FridgeItem
    let product: Product
    let daysLeft: Int

    var id: UUID { fridgeItem.id }
    var isExpired: Bool { daysLeft < 0 }
}

@Observable
final class TodayAndMenuViewModel {
    let householdID: UUID
    private let mealPlanRepository: MealPlanRepository
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let fridgeRepository: FridgeRepository
    private let plannerSettingsRepository: PlannerSettingsRepository

    var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    var isMonthExpanded: Bool = false

    private(set) var allSlots: [MealSlot] = []
    private(set) var allRecipes: [Recipe] = []
    private(set) var recipesByID: [UUID: Recipe] = [:]
    private(set) var productsByID: [UUID: Product] = [:]
    private(set) var fridgeItems: [FridgeItem] = []
    private(set) var settings: PlannerSettings
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.householdID = dependencies.currentHouseholdID
        self.mealPlanRepository = dependencies.mealPlanRepository
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
        self.settings = PlannerSettings(householdID: dependencies.currentHouseholdID)
    }

    // MARK: - Календарь

    var visibleWeekDates: [Date] {
        let calendar = Calendar.current
        let anchor = calendar.startOfDay(for: selectedDate)
        let weekday = calendar.component(.weekday, from: anchor)
        let mondayOffset = (weekday + 5) % 7
        let start = calendar.date(byAdding: .day, value: -mondayOffset, to: anchor) ?? anchor
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var visibleMonthDates: [Date?] {
        let calendar = Calendar.current
        let anchor = calendar.startOfDay(for: selectedDate)
        guard let range = calendar.range(of: .day, in: .month, for: anchor),
              let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: anchor)) else {
            return [anchor]
        }
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingEmptyCount = (firstWeekday + 5) % 7
        var days: [Date?] = Array(repeating: nil, count: leadingEmptyCount)
        for day in range {
            days.append(calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth))
        }
        return days
    }

    func shiftWeek(by delta: Int) {
        if let shifted = Calendar.current.date(byAdding: .day, value: delta * 7, to: selectedDate) {
            selectedDate = Calendar.current.startOfDay(for: shifted)
        }
    }

    func shiftMonth(by delta: Int) {
        if let shifted = Calendar.current.date(byAdding: .month, value: delta, to: selectedDate) {
            selectedDate = Calendar.current.startOfDay(for: shifted)
        }
    }

    func jumpToToday() {
        selectedDate = Calendar.current.startOfDay(for: Date())
    }

    func dayIndicator(for date: Date) -> DayMenuIndicator {
        let items = slots(on: date)
        guard !items.isEmpty else { return .none }
        let hasMissing = items.contains { item in
            if case .missingIngredients = item.availability {
                return true
            }
            return false
        }
        return hasMissing ? .hasMissing : .allReady
    }

    // MARK: - Меню дня и сводки

    var slotsForSelectedDate: [MealSlotDisplayItem] {
        slots(on: selectedDate)
    }

    var dayNutritionSummary: DayNutritionSummary {
        let daySlots = allSlots.filter {
            $0.deletedAt == nil && Calendar.current.isDate($0.date, inSameDayAs: selectedDate)
        }
        return NutritionEngine.summarizeDayNutrition(
            slots: daySlots,
            recipesByID: recipesByID,
            productsByID: productsByID
        )
    }

    var pendingSlotsForCooking: [MealSlotDisplayItem] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let mealOrder: [MealType: Int] = [.breakfast: 0, .lunch: 1, .dinner: 2, .snack: 3]

        return allSlots
            .filter { slot in
                slot.deletedAt == nil &&
                !slot.status.isCooked &&
                calendar.startOfDay(for: slot.date) >= today
            }
            .sorted { lhs, rhs in
                let lDay = calendar.startOfDay(for: lhs.date)
                let rDay = calendar.startOfDay(for: rhs.date)
                if lDay != rDay { return lDay < rDay }
                return (mealOrder[lhs.mealType] ?? 9) < (mealOrder[rhs.mealType] ?? 9)
            }
            .compactMap { slotDisplayItem(for: $0) }
    }

    var expiringSoonItems: [ExpiringFridgeDisplayItem] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return fridgeItems
            .filter { $0.deletedAt == nil && $0.quantityInBaseUnit > 0 }
            .compactMap { item -> ExpiringFridgeDisplayItem? in
                guard let expiresAt = item.expiresAt,
                      let product = productsByID[item.productID] else { return nil }
                let expDay = calendar.startOfDay(for: expiresAt)
                let daysLeft = calendar.dateComponents([.day], from: today, to: expDay).day ?? 0
                guard daysLeft <= 3 else { return nil }
                return ExpiringFridgeDisplayItem(fridgeItem: item, product: product, daysLeft: daysLeft)
            }
            .sorted { $0.daysLeft < $1.daysLeft }
    }

    var readyToCookRecipes: [Recipe] {
        allRecipes.filter { recipe in
            guard recipe.deletedAt == nil && !recipe.ingredients.isEmpty else { return false }
            let estimate = CostAndDeductionEngine.estimateRecipeCost(
                recipe: recipe,
                servings: recipe.baseServings,
                productsByID: productsByID,
                fridgeItems: fridgeItems
            )
            if case .readyToCook = estimate.availability {
                return true
            }
            return false
        }
    }

    func displayedMealTypes(for date: Date) -> [MealType] {
        let base = settings.enabledMealTypes.isEmpty
            ? [.breakfast, .lunch, .dinner]
            : settings.enabledMealTypes
        let existingTypes = slots(on: date).map(\.slot.mealType)
        let combined = Set(base).union(existingTypes)
        let order: [MealType: Int] = [.breakfast: 0, .lunch: 1, .dinner: 2, .snack: 3]
        return combined.sorted { (order[$0] ?? 9) < (order[$1] ?? 9) }
    }

    func slots(for mealType: MealType, on date: Date) -> [MealSlotDisplayItem] {
        slots(on: date).filter { $0.slot.mealType == mealType }
    }

    private func slots(on date: Date) -> [MealSlotDisplayItem] {
        let calendar = Calendar.current
        let targetDay = calendar.startOfDay(for: date)
        let mealOrder: [MealType: Int] = [.breakfast: 0, .lunch: 1, .dinner: 2, .snack: 3]

        return allSlots
            .filter { $0.deletedAt == nil && calendar.isDate($0.date, inSameDayAs: targetDay) }
            .sorted { (mealOrder[$0.mealType] ?? 9) < (mealOrder[$1.mealType] ?? 9) }
            .compactMap { slotDisplayItem(for: $0) }
    }

    private func slotDisplayItem(for slot: MealSlot) -> MealSlotDisplayItem? {
        guard let recipe = recipesByID[slot.recipeID] else { return nil }
        let estimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipe,
            servings: slot.servings,
            productsByID: productsByID,
            fridgeItems: fridgeItems
        )
        let state: MealSlotAvailabilityState
        if slot.status.isCooked {
            state = .cooked
        } else {
            switch estimate.availability {
            case .readyToCook:
                state = .readyToCook
            case .missingIngredients(let count):
                state = .missingIngredients(count: count)
            }
        }
        let nutrition = NutritionEngine.estimateRecipeNutrition(
            recipe: recipe,
            servings: slot.servings,
            productsByID: productsByID
        )
        let kcalPerServing = nutrition.hasData ? Int(nutrition.perServing.calories.rounded()) : nil

        return MealSlotDisplayItem(
            slot: slot,
            recipe: recipe,
            availability: state,
            estimatedCost: estimate.totalCost,
            caloriesPerServing: kcalPerServing
        )
    }

    // MARK: - Загрузка и действия

    func load() async {
        do {
            let calendar = Calendar.current
            let start = calendar.date(byAdding: .day, value: -31, to: Date()) ?? Date()
            let end = calendar.date(byAdding: .day, value: 45, to: Date()) ?? Date()

            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: start, to: end)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)

            let (slots, recipes, products, fridge, loadedSettings) = try await (
                slotsTask, recipesTask, productsTask, fridgeTask, settingsTask
            )

            self.allSlots = slots
            self.allRecipes = recipes
            self.recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            self.productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.fridgeItems = fridge
            self.settings = loadedSettings
        } catch {
            errorMessage = "Не удалось загрузить меню: \(error.localizedDescription)"
        }
    }

    func addSlot(date: Date, mealType: MealType, recipe: Recipe, servings: Int) async {
        let slot = MealSlot(
            householdID: householdID,
            date: Calendar.current.startOfDay(for: date),
            mealType: mealType,
            recipeID: recipe.id,
            servings: servings,
            status: .planned
        )
        do {
            try await mealPlanRepository.save(slot)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteSlot(id: UUID) async {
        do {
            try await mealPlanRepository.delete(id: id)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateSlotServings(_ slot: MealSlot, servings: Int) async {
        var updated = slot
        updated.servings = max(1, min(20, servings))
        updated.updatedAt = Date()
        do {
            try await mealPlanRepository.save(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func replaceSlot(_ slot: MealSlot, with recipe: Recipe, mealType: MealType, servings: Int) async {
        let newSlot = MealSlot(
            householdID: householdID,
            date: Calendar.current.startOfDay(for: slot.date),
            mealType: mealType,
            recipeID: recipe.id,
            servings: max(1, min(20, servings)),
            status: .planned
        )
        do {
            try await mealPlanRepository.delete(id: slot.id)
            try await mealPlanRepository.save(newSlot)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleSlotCooked(_ item: MealSlotDisplayItem) async {
        var updatedSlot = item.slot
        updatedSlot.status = item.slot.status.isCooked ? .planned : .cooked
        updatedSlot.updatedAt = Date()
        do {
            try await mealPlanRepository.save(updatedSlot)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func markSlotsCooked(selections: [(slot: MealSlot?, recipe: Recipe, servings: Int)]) async {
        guard !selections.isEmpty else { return }
        let now = Date()
        let dishes = selections.map { (recipe: $0.recipe, servings: $0.servings) }
        let updatedFridge = CostAndDeductionEngine.deductIngredients(
            dishes: dishes,
            productsByID: productsByID,
            fridgeItems: fridgeItems,
            now: now
        )

        var updatedSlots: [MealSlot] = []
        for selection in selections {
            if var slot = selection.slot {
                slot.servings = selection.servings
                slot.status = .cooked
                slot.updatedAt = now
                updatedSlots.append(slot)
            }
        }

        do {
            if !updatedFridge.isEmpty {
                try await fridgeRepository.upsertBatch(updatedFridge)
            }
            if !updatedSlots.isEmpty {
                try await mealPlanRepository.saveBatch(updatedSlots)
            }
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func generateDraftPlan(daysCount: Int, mealTypes: [MealType], servings: Int, mode: SmartPlannerMode) -> [MealSlot] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: selectedDate)
        var targets: [SmartSlotTarget] = []
        for offset in 0..<daysCount {
            if let date = calendar.date(byAdding: .day, value: offset, to: start) {
                for mealType in mealTypes {
                    targets.append(SmartSlotTarget(date: date, mealType: mealType, servings: servings))
                }
            }
        }
        return SmartPlannerEngine.generatePlan(
            householdID: householdID,
            targets: targets,
            recipes: allRecipes,
            productsByID: productsByID,
            fridgeItems: fridgeItems,
            mode: mode
        )
    }

    func applyDraftPlan(_ slots: [MealSlot]) async {
        do {
            try await mealPlanRepository.saveBatch(slots)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
