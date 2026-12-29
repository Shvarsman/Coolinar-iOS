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
    private let wasteRepository: WasteRepository
    private let mealPlanRepository: MealPlanRepository
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let productVariantRepository: ProductVariantRepository
    private let fridgeRepository: FridgeRepository
    private let storeRepository: StoreRepository
    private let storePriceRepository: StorePriceRepository

    var settings: PlannerSettings
    private(set) var stores: [Store] = []
    private(set) var storePrices: [StoreProductPrice] = []
    private(set) var budgetSummary: BudgetSummary
    private(set) var wasteSummary: WasteSummary
    private(set) var plannedWeeklyCost: Double = 0
    private(set) var actualWeeklySpent: Double = 0
    private(set) var actualMonthlySpent: Double = 0
    private(set) var previousMonthSpent: Double = 0
    private(set) var spendingByCategory: [CategorySpending] = []
    private(set) var recentPurchases: [PurchaseRecord] = []
    var errorMessage: String?

    private var allLoadedRecords: [PurchaseRecord] = []
    private var allWasteRecords: [WasteRecord] = []
    private var upcomingPlannedSlots: [MealSlot] = []
    private var cachedRecipesByID: [UUID: Recipe] = [:]
    private var cachedProductsByID: [UUID: Product] = [:]
    private var cachedVariantsByID: [UUID: ProductVariant] = [:]
    private var cachedFridgeItems: [FridgeItem] = []

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
        self.purchaseHistoryRepository = dependencies.purchaseHistoryRepository
        self.wasteRepository = dependencies.wasteRepository
        self.mealPlanRepository = dependencies.mealPlanRepository
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.productVariantRepository = dependencies.productVariantRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.storeRepository = dependencies.storeRepository
        self.storePriceRepository = dependencies.storePriceRepository
        let initialSettings = PlannerSettings(householdID: dependencies.currentHouseholdID)
        self.settings = initialSettings
        self.budgetSummary = BudgetEngine.summarize(
            period: initialSettings.budgetPeriod,
            limit: initialSettings.activeBudgetLimit,
            records: [],
            plannedRemainingCost: 0
        )
        self.wasteSummary = BudgetEngine.summarizeWaste(
            period: initialSettings.budgetPeriod,
            records: [],
            actualSpent: 0
        )
    }

    var currencySymbol: String {
        CoolinarCurrency.symbol(for: settings.currency)
    }

    func load() async {
        do {
            let calendar = Calendar.current
            let now = Date()
            let startOfToday = calendar.startOfDay(for: now)
            let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
            let weekAhead = calendar.date(byAdding: .day, value: 7, to: startOfToday) ?? now
            let weekAgo = calendar.date(byAdding: .day, value: -7, to: startOfToday) ?? now
            let monthBounds = BudgetEngine.periodBounds(for: .month, now: now, calendar: calendar)
            let slotsEnd = max(weekAhead, monthBounds.endExclusive)

            let startOfMonth = monthBounds.start
            let startOfPrevMonth = calendar.date(byAdding: .month, value: -1, to: startOfMonth) ?? now

            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)
            async let recordsTask = purchaseHistoryRepository.fetchRecords(householdID: householdID, from: startOfPrevMonth, to: endOfToday)
            async let wasteTask = wasteRepository.fetchRecords(householdID: householdID, from: startOfPrevMonth, to: endOfToday)
            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: startOfToday, to: slotsEnd)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let variantsTask = productVariantRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let storesTask = storeRepository.fetchAll()
            async let storePricesTask = storePriceRepository.fetchAll(householdID: householdID)

            let (loadedSettings, records, wasteRecords, slots, recipes, products, variants, fridge, loadedStores, loadedPrices) = try await (
                settingsTask, recordsTask, wasteTask, slotsTask, recipesTask, productsTask, variantsTask, fridgeTask, storesTask, storePricesTask
            )

            self.settings = loadedSettings
            self.stores = loadedStores
            self.storePrices = loadedPrices
            CoolinarCurrency.currentCode = loadedSettings.currency
            self.recentPurchases = records
            self.allLoadedRecords = records
            self.allWasteRecords = wasteRecords
            self.upcomingPlannedSlots = slots.filter { $0.deletedAt == nil && $0.status == .planned }

            let recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.cachedRecipesByID = recipesByID
            self.cachedProductsByID = productsByID
            self.cachedVariantsByID = Dictionary(uniqueKeysWithValues: variants.map { ($0.id, $0) })
            self.cachedFridgeItems = fridge

            // Плановая стоимость меню на ближайшие 7 дней
            var planned: Double = 0
            for slot in self.upcomingPlannedSlots where slot.date < weekAhead {
                planned += estimatedCost(for: slot)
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

            recalculateBudgetSummary(now: now)
        } catch {
            errorMessage = "Не удалось загрузить статистику: \(error.localizedDescription)"
        }
    }

    func setBudgetPeriod(_ period: BudgetPeriod) async {
        settings.budgetPeriod = period
        recalculateBudgetSummary()
        await saveSettings()
    }

    func setBudgetLimit(_ limit: Double?, for period: BudgetPeriod) async {
        let normalized = limit.flatMap { $0 > 0 ? $0 : nil }
        switch period {
        case .week:
            settings.weeklyBudgetLimit = normalized
        case .month:
            settings.monthlyBudgetLimit = normalized
        }
        settings.budgetPeriod = period
        recalculateBudgetSummary()
        await saveSettings()
    }

    private func recalculateBudgetSummary(now: Date = Date()) {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: now)
        let bounds = BudgetEngine.periodBounds(for: settings.budgetPeriod, now: now, calendar: calendar)

        let plannedRemaining = upcomingPlannedSlots
            .filter { $0.date >= startOfToday && $0.date < bounds.endExclusive }
            .reduce(0.0) { $0 + estimatedCost(for: $1) }

        self.budgetSummary = BudgetEngine.summarize(
            period: settings.budgetPeriod,
            limit: settings.activeBudgetLimit,
            records: allLoadedRecords,
            plannedRemainingCost: plannedRemaining,
            now: now,
            calendar: calendar
        )
        self.wasteSummary = BudgetEngine.summarizeWaste(
            period: settings.budgetPeriod,
            records: allWasteRecords,
            actualSpent: self.budgetSummary.actualSpent,
            now: now,
            calendar: calendar
        )
    }

    func setPreferredStore(_ storeID: UUID?) async {
        settings.preferredStoreID = storeID
        recalculateBudgetSummary()
        await saveSettings()
    }

    func setDailyCalorieLimit(_ limit: Double?) async {
        settings.dailyCalorieLimit = limit.flatMap { $0 > 0 ? $0 : nil }
        await saveSettings()
    }

    private func estimatedCost(for slot: MealSlot) -> Double {
        if let recipeID = slot.recipeID, let recipe = cachedRecipesByID[recipeID] {
            let est = CostAndDeductionEngine.estimateRecipeCost(
                recipe: recipe,
                servings: slot.servings,
                productsByID: cachedProductsByID,
                fridgeItems: cachedFridgeItems,
                variantsByID: cachedVariantsByID,
                storePrices: storePrices,
                preferredStoreID: settings.preferredStoreID
            )
            return est.totalCost ?? 0
        } else if let productID = slot.productID,
                  let qty = slot.productQuantityInBaseUnit,
                  qty > 0,
                  let product = cachedProductsByID[productID] {
            let est = CostAndDeductionEngine.estimateProductSlotCost(
                product: product,
                quantityInBaseUnit: qty,
                fridgeItems: cachedFridgeItems,
                variantsByID: cachedVariantsByID,
                storePrices: storePrices,
                preferredStoreID: settings.preferredStoreID
            )
            return est.totalCost ?? 0
        }
        return 0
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
