import Foundation
import Observation

struct CategorySpending: Identifiable, Equatable {
    let category: ProductCategory
    let amount: Double
    let share: Double

    var id: ProductCategory { category }
}

@Observable
final class ProfileAndBudgetViewModel {
    private let dependencies: AppDependencies
    var householdID: UUID { dependencies.currentHouseholdID }
    private let plannerSettingsRepository: PlannerSettingsRepository
    private let purchaseHistoryRepository: PurchaseHistoryRepository
    private let mealPlanRepository: MealPlanRepository
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let fridgeRepository: FridgeRepository

    var settings: PlannerSettings
    private(set) var plannedWeeklyCost: Double = 0
    private(set) var actualWeeklySpent: Double = 0
    private(set) var actualMonthlySpent: Double = 0
    private(set) var previousMonthSpent: Double = 0
    private(set) var spendingByCategory: [CategorySpending] = []
    private(set) var recentPurchases: [PurchaseRecord] = []
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
        self.purchaseHistoryRepository = dependencies.purchaseHistoryRepository
        self.mealPlanRepository = dependencies.mealPlanRepository
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.settings = PlannerSettings(householdID: dependencies.currentHouseholdID)
    }

    var currencySymbol: String {
        CoolinarCurrency.symbol(for: settings.currency)
    }

    func load() async {
        do {
            let calendar = Calendar.current
            let now = Date()
            let startOfToday = calendar.startOfDay(for: now)
            let weekAhead = calendar.date(byAdding: .day, value: 7, to: startOfToday) ?? now
            let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now

            let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
            let startOfPrevMonth = calendar.date(byAdding: .month, value: -1, to: startOfMonth) ?? now

            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)
            async let recordsTask = purchaseHistoryRepository.fetchRecords(householdID: householdID, from: startOfPrevMonth, to: now)
            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: startOfToday, to: weekAhead)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)

            let (loadedSettings, records, slots, recipes, products, fridge) = try await (
                settingsTask, recordsTask, slotsTask, recipesTask, productsTask, fridgeTask
            )

            self.settings = loadedSettings
            CoolinarCurrency.currentCode = loadedSettings.currency
            self.recentPurchases = records

            let recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })

            // Плановая стоимость меню на ближайшие 7 дней
            var planned: Double = 0
            for slot in slots where slot.deletedAt == nil && slot.status == .planned {
                if let recipeID = slot.recipeID, let recipe = recipesByID[recipeID] {
                    let est = CostAndDeductionEngine.estimateRecipeCost(
                        recipe: recipe,
                        servings: slot.servings,
                        productsByID: productsByID,
                        fridgeItems: fridge
                    )
                    planned += est.totalCost ?? 0
                } else if let productID = slot.productID,
                          let qty = slot.productQuantityInBaseUnit,
                          qty > 0,
                          let product = productsByID[productID] {
                    let est = CostAndDeductionEngine.estimateProductSlotCost(
                        product: product,
                        quantityInBaseUnit: qty,
                        fridgeItems: fridge
                    )
                    planned += est.totalCost ?? 0
                }
            }
            self.plannedWeeklyCost = planned

            // Фактические траты
            self.actualWeeklySpent = records
                .filter { $0.purchasedAt >= weekAgo }
                .reduce(0) { $0 + $1.totalPrice }

            let currentMonthRecords = records.filter { $0.purchasedAt >= startOfMonth }
            self.actualMonthlySpent = currentMonthRecords.reduce(0) { $0 + $1.totalPrice }

            self.previousMonthSpent = records
                .filter { $0.purchasedAt >= startOfPrevMonth && $0.purchasedAt < startOfMonth }
                .reduce(0) { $0 + $1.totalPrice }

            // Разбивка по категориям за текущий месяц
            var totalsByCat: [ProductCategory: Double] = [:]
            for record in currentMonthRecords {
                let category = record.productID.flatMap { productsByID[$0]?.category } ?? .other
                totalsByCat[category, default: 0] += record.totalPrice
            }
            let totalMonth = max(1, actualMonthlySpent)
            self.spendingByCategory = totalsByCat
                .map { CategorySpending(category: $0.key, amount: $0.value, share: $0.value / totalMonth) }
                .sorted { $0.amount > $1.amount }
        } catch {
            errorMessage = "Не удалось загрузить статистику: \(error.localizedDescription)"
        }
    }

    func saveSettings() async {
        settings.updatedAt = Date()
        CoolinarCurrency.currentCode = settings.currency
        do {
            try await plannerSettingsRepository.save(settings)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleCookingWeekday(_ day: Int) async {
        if settings.cookingWeekdays.contains(day) {
            settings.cookingWeekdays.removeAll { $0 == day }
        } else {
            settings.cookingWeekdays.append(day)
            settings.cookingWeekdays.sort()
        }
        await saveSettings()
    }

    func toggleMealType(_ type: MealType) async {
        if settings.enabledMealTypes.contains(type) {
            if settings.enabledMealTypes.count > 1 {
                settings.enabledMealTypes.removeAll { $0 == type }
            }
        } else {
            settings.enabledMealTypes.append(type)
        }
        await saveSettings()
    }
}
