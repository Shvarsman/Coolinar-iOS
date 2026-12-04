import Foundation
import Observation

enum PlannerHorizon: String, CaseIterable, Identifiable {
    case week = "Неделя"
    case month = "Месяц"

    var id: String { rawValue }
}

enum MealSlotAvailabilityState: Equatable {
    case readyInFridge(remainingServings: Int)
    case readyToCook
    case missingIngredients(count: Int)

    var title: String {
        switch self {
        case .readyInFridge(let servings):
            return "Готово в холодильнике (\(servings) порц.)"
        case .readyToCook:
            return "Можно приготовить сейчас"
        case .missingIngredients(let count):
            return "Не хватает продуктов: \(count)"
        }
    }
}

struct MealSlotDisplayItem: Identifiable, Equatable {
    let slot: MealSlot
    let recipe: Recipe
    let availability: MealSlotAvailabilityState
    let estimatedCost: Double?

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
    private let preparedDishRepository: PreparedDishRepository
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let fridgeRepository: FridgeRepository
    private let plannerSettingsRepository: PlannerSettingsRepository

    var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    var horizon: PlannerHorizon = .week

    private(set) var preparedDishes: [PreparedDishDisplayItem] = []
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
        self.preparedDishRepository = dependencies.preparedDishRepository
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
        self.settings = PlannerSettings(householdID: dependencies.currentHouseholdID)
    }

    var visibleDates: [Date] {
        let calendar = Calendar.current
        let anchor = calendar.startOfDay(for: selectedDate)
        switch horizon {
        case .week:
            let weekday = calendar.component(.weekday, from: anchor)
            let mondayOffset = (weekday + 5) % 7
            let start = calendar.date(byAdding: .day, value: -mondayOffset, to: anchor) ?? anchor
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        case .month:
            guard let range = calendar.range(of: .day, in: .month, for: anchor),
                  let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: anchor)) else {
                return [anchor]
            }
            return range.compactMap { day -> Date? in
                calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth)
            }
        }
    }

    var datesWithMeals: Set<Date> {
        let calendar = Calendar.current
        return Set(allSlots.filter { $0.deletedAt == nil }.map { calendar.startOfDay(for: $0.date) })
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

    var slotsForSelectedDate: [MealSlotDisplayItem] {
        let calendar = Calendar.current
        let targetDay = calendar.startOfDay(for: selectedDate)

        var preparedByRecipe: [UUID: Int] = [:]
        for item in preparedDishes {
            preparedByRecipe[item.dish.recipeID, default: 0] += item.dish.remainingServings
        }

        let mealOrder: [MealType: Int] = [.breakfast: 0, .lunch: 1, .dinner: 2, .snack: 3]

        return allSlots
            .filter { $0.deletedAt == nil && calendar.isDate($0.date, inSameDayAs: targetDay) }
            .sorted { (mealOrder[$0.mealType] ?? 9) < (mealOrder[$1.mealType] ?? 9) }
            .compactMap { slot -> MealSlotDisplayItem? in
                guard let recipe = recipesByID[slot.recipeID] else { return nil }
                let estimate = CostAndDeductionEngine.estimateRecipeCost(
                    recipe: recipe,
                    servings: slot.servings,
                    productsByID: productsByID,
                    fridgeItems: fridgeItems
                )
                let preparedServings = preparedByRecipe[recipe.id, default: 0]
                let state: MealSlotAvailabilityState
                if preparedServings > 0 || slot.status == .coveredByPrepared {
                    state = .readyInFridge(remainingServings: max(preparedServings, slot.servings))
                } else {
                    switch estimate.availability {
                    case .readyToCook:
                        state = .readyToCook
                    case .missingIngredients(let count):
                        state = .missingIngredients(count: count)
                    }
                }
                return MealSlotDisplayItem(
                    slot: slot,
                    recipe: recipe,
                    availability: state,
                    estimatedCost: estimate.totalCost
                )
            }
    }

    func load() async {
        do {
            let calendar = Calendar.current
            let start = calendar.date(byAdding: .day, value: -31, to: Date()) ?? Date()
            let end = calendar.date(byAdding: .day, value: 45, to: Date()) ?? Date()

            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: start, to: end)
            async let dishesTask = preparedDishRepository.fetchActive(householdID: householdID)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)

            let (slots, dishes, recipes, products, fridge, loadedSettings) = try await (
                slotsTask, dishesTask, recipesTask, productsTask, fridgeTask, settingsTask
            )

            self.allSlots = slots
            self.allRecipes = recipes
            self.recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            self.productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.fridgeItems = fridge
            self.settings = loadedSettings

            self.preparedDishes = dishes.compactMap { dish in
                guard let recipe = recipesByID[dish.recipeID] else { return nil }
                return PreparedDishDisplayItem(dish: dish, recipeTitle: recipe.title, recipeCategory: recipe.category)
            }
        } catch {
            errorMessage = "Не удалось загрузить меню: \(error.localizedDescription)"
        }
    }

    func consumeOneServing(for item: PreparedDishDisplayItem) async {
        let updated = CostAndDeductionEngine.consumePreparedDish(item.dish, servings: 1)
        do {
            try await preparedDishRepository.save(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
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

    func cookSlot(_ slotItem: MealSlotDisplayItem, servings: Int) async -> Bool {
        let result = CostAndDeductionEngine.cookBatch(
            recipe: slotItem.recipe,
            cookedServings: servings,
            productsByID: productsByID,
            fridgeItems: fridgeItems
        )
        var updatedSlot = slotItem.slot
        updatedSlot.status = .coveredByPrepared
        updatedSlot.preparedDishID = result.preparedDish.id
        updatedSlot.updatedAt = Date()

        do {
            try await fridgeRepository.upsertBatch(result.updatedFridgeItems)
            try await preparedDishRepository.save(result.preparedDish)
            try await mealPlanRepository.save(updatedSlot)
            await load()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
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
