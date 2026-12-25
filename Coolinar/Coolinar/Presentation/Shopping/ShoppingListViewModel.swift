import Foundation
import Observation

struct PendingPurchase: Equatable {
    let product: Product
    var quantityInBaseUnit: Double
    var totalPrice: Double
}

@Observable
final class ShoppingListViewModel {
    let householdID: UUID
    private let mealPlanRepository: MealPlanRepository
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let fridgeRepository: FridgeRepository
    private let preparedDishRepository: PreparedDishRepository
    private let shoppingRepository: ShoppingRepository
    private let purchaseHistoryRepository: PurchaseHistoryRepository

    private(set) var calculation = ShoppingCalculationResult(requirements: [], tasteReminders: [], manualItems: [])
    private(set) var allProducts: [Product] = []
    private(set) var productsByID: [UUID: Product] = [:]
    private(set) var fridgeByProductID: [UUID: FridgeItem] = [:]
    var checkedRequirements: [UUID: PendingPurchase] = [:]
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.householdID = dependencies.currentHouseholdID
        self.mealPlanRepository = dependencies.mealPlanRepository
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.preparedDishRepository = dependencies.preparedDishRepository
        self.shoppingRepository = dependencies.shoppingRepository
        self.purchaseHistoryRepository = dependencies.purchaseHistoryRepository
    }

    var checkedManualItems: [ShoppingListItem] {
        calculation.manualItems.filter { $0.isPurchased }
    }

    var checkedCount: Int {
        checkedRequirements.count + checkedManualItems.count
    }

    var hasCheckedCatalogProducts: Bool {
        !checkedRequirements.isEmpty || checkedManualItems.contains { $0.productID != nil }
    }

    var totalItemsCount: Int {
        calculation.requirements.count + calculation.manualItems.filter { !$0.isPurchased }.count
    }

    func load() async {
        do {
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 30, to: start) ?? start

            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: start, to: end)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let preparedTask = preparedDishRepository.fetchActive(householdID: householdID)
            async let manualTask = shoppingRepository.fetchManualItems(householdID: householdID)

            let (slots, recipes, products, fridge, prepared, manual) = try await (
                slotsTask, recipesTask, productsTask, fridgeTask, preparedTask, manualTask
            )

            self.allProducts = products
            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.productsByID = productsByID
            let recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            self.fridgeByProductID = Dictionary(
                fridge.filter { $0.deletedAt == nil }.map { ($0.productID, $0) },
                uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
            )

            self.calculation = ShoppingListCalculator.calculate(
                mealSlots: slots,
                recipesByID: recipesByID,
                productsByID: productsByID,
                fridgeItems: fridge,
                preparedDishes: [],
                manualItems: manual
            )

            let activeRequirementIDs = Set(self.calculation.requirements.map(\.product.id))
            self.checkedRequirements = self.checkedRequirements.filter { activeRequirementIDs.contains($0.key) }
        } catch {
            errorMessage = "Не удалось рассчитать список покупок: \(error.localizedDescription)"
        }
    }

    func markRequirementPurchased(product: Product, quantityInBaseUnit: Double, totalPrice: Double) {
        checkedRequirements[product.id] = PendingPurchase(
            product: product,
            quantityInBaseUnit: quantityInBaseUnit,
            totalPrice: totalPrice
        )
    }

    func uncheckRequirement(productID: UUID) {
        checkedRequirements.removeValue(forKey: productID)
    }

    func commitCheckedPurchases() async {
        let purchasedManual = checkedManualItems
        guard checkedCount > 0 else { return }

        var fridgeUpdatesByProductID: [UUID: FridgeItem] = [:]
        var records: [PurchaseRecord] = []
        let now = Date()

        for pending in checkedRequirements.values {
            let existing = fridgeUpdatesByProductID[pending.product.id] ?? fridgeByProductID[pending.product.id]
            let result = CostAndDeductionEngine.completePurchase(
                householdID: householdID,
                product: pending.product,
                purchasedQuantityInBaseUnit: pending.quantityInBaseUnit,
                totalPrice: pending.totalPrice,
                existingFridgeItem: existing,
                purchasedAt: now
            )
            fridgeUpdatesByProductID[pending.product.id] = result.updatedFridgeItem
            records.append(result.purchaseRecord)
        }

        for item in purchasedManual {
            if let productID = item.productID, let product = productsByID[productID] {
                let qty = item.quantityInBaseUnit ?? (product.baseUnit == .piece ? 1 : 500)
                let price = item.purchasedPriceTotal ?? 0
                let existing = fridgeUpdatesByProductID[product.id] ?? fridgeByProductID[product.id]
                let result = CostAndDeductionEngine.completePurchase(
                    householdID: householdID,
                    product: product,
                    purchasedQuantityInBaseUnit: qty,
                    totalPrice: price,
                    existingFridgeItem: existing,
                    purchasedAt: now
                )
                fridgeUpdatesByProductID[product.id] = result.updatedFridgeItem
                records.append(result.purchaseRecord)
            }
        }

        do {
            if !fridgeUpdatesByProductID.isEmpty {
                try await fridgeRepository.upsertBatch(Array(fridgeUpdatesByProductID.values))
            }
            for record in records {
                try await purchaseHistoryRepository.recordPurchase(record)
            }
            for item in purchasedManual {
                try await shoppingRepository.delete(id: item.id)
            }
            checkedRequirements.removeAll()
            await load()
        } catch {
            errorMessage = "Ошибка переноса покупок: \(error.localizedDescription)"
        }
    }

    func addManualProduct(product: Product, quantity: Double, unit: MeasurementUnit) async {
        let baseQty = UnitConverter.toBaseUnit(
            quantity: quantity,
            from: unit,
            expectedBaseUnit: product.baseUnit
        ) ?? quantity

        let item = ShoppingListItem(
            householdID: householdID,
            productID: product.id,
            customName: product.name,
            quantityInBaseUnit: baseQty,
            displayUnit: unit,
            isManual: true
        )
        do {
            try await shoppingRepository.save(item)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addManualItem(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let item = ShoppingListItem(
            householdID: householdID,
            customName: trimmed,
            isManual: true
        )
        do {
            try await shoppingRepository.save(item)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleManualItem(_ item: ShoppingListItem) async {
        var updated = item
        updated.isPurchased.toggle()
        updated.updatedAt = Date()
        do {
            try await shoppingRepository.save(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteManualItem(id: UUID) async {
        do {
            try await shoppingRepository.delete(id: id)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
