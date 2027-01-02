import Foundation
import Observation

struct PendingPurchase: Equatable {
    let product: Product
    let variantID: UUID?
    var quantityInBaseUnit: Double
    var totalPrice: Double
    var storeID: UUID? = nil
}

struct CheckoutDraftItem: Identifiable, Equatable {
    enum Source: Equatable {
        case requirement(id: UUID)
        case manual(item: ShoppingListItem)
    }

    let id: UUID
    let source: Source
    let product: Product?
    let variant: ProductVariant?
    let displayName: String
    var quantityInBaseUnit: Double
    var totalPrice: Double
}

@Observable
final class ShoppingListViewModel {
    let householdID: UUID
    private let mealPlanRepository: MealPlanRepository
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let productVariantRepository: ProductVariantRepository
    private let fridgeRepository: FridgeRepository
    private let preparedDishRepository: PreparedDishRepository
    private let shoppingRepository: ShoppingRepository
    private let purchaseHistoryRepository: PurchaseHistoryRepository
    private let storeRepository: StoreRepository
    private let storePriceRepository: StorePriceRepository
    private let plannerSettingsRepository: PlannerSettingsRepository

    private(set) var calculation = ShoppingCalculationResult(requirements: [], tasteReminders: [], manualItems: [])
    private(set) var allProducts: [Product] = []
    private(set) var productsByID: [UUID: Product] = [:]
    private(set) var variantsByID: [UUID: ProductVariant] = [:]
    private(set) var fridgeByKey: [FridgeVariantKey: FridgeItem] = [:]
    private(set) var fridgeQuantityByProductID: [UUID: String] = [:]
    private(set) var frequentScoreByProductID: [UUID: Int] = [:]
    private var fridgeItems: [FridgeItem] = []
    private(set) var stores: [Store] = []
    private(set) var storePrices: [StoreProductPrice] = []
    private(set) var settings: PlannerSettings
    var checkedRequirements: [UUID: PendingPurchase] = [:]
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.householdID = dependencies.currentHouseholdID
        self.mealPlanRepository = dependencies.mealPlanRepository
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.productVariantRepository = dependencies.productVariantRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.preparedDishRepository = dependencies.preparedDishRepository
        self.shoppingRepository = dependencies.shoppingRepository
        self.purchaseHistoryRepository = dependencies.purchaseHistoryRepository
        self.storeRepository = dependencies.storeRepository
        self.storePriceRepository = dependencies.storePriceRepository
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
        self.settings = PlannerSettings(householdID: dependencies.currentHouseholdID)
    }

    var preferredStore: Store? {
        guard let id = settings.preferredStoreID else { return nil }
        return stores.first { $0.id == id }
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

    var uncheckedRequirementsHaveMissingPrices: Bool {
        calculation.requirements
            .filter { checkedRequirements[$0.id] == nil }
            .contains { ($0.estimatedTotalPrice ?? 0) <= 0 }
    }

    var uncheckedRequirementsEstimatedTotal: Double? {
        let unchecked = calculation.requirements.filter { checkedRequirements[$0.id] == nil }
        guard !unchecked.isEmpty else { return nil }
        var total: Double = 0
        for req in unchecked {
            guard let price = req.estimatedTotalPrice, price > 0 else { return nil }
            total += price
        }
        return total
    }

    var manualHasMissingPrices: Bool {
        calculation.manualItems
            .filter { !$0.isPurchased }
            .contains { (estimatedPrice(for: $0) ?? 0) <= 0 }
    }

    var manualEstimatedTotalCost: Double? {
        let unchecked = calculation.manualItems.filter { !$0.isPurchased }
        guard !unchecked.isEmpty else { return nil }
        var total: Double = 0
        for item in unchecked {
            guard let price = estimatedPrice(for: item), price > 0 else { return nil }
            total += price
        }
        return total
    }

    var uncheckedAllHaveMissingPrices: Bool {
        uncheckedRequirementsHaveMissingPrices || manualHasMissingPrices
    }

    var uncheckedAllEstimatedTotal: Double? {
        let reqTotal = uncheckedRequirementsEstimatedTotal
        let manTotal = manualEstimatedTotalCost
        if reqTotal == nil && manTotal == nil {
            return nil
        }
        guard !uncheckedAllHaveMissingPrices else { return nil }
        return (reqTotal ?? 0) + (manTotal ?? 0)
    }

    func estimatedPrice(for manualItem: ShoppingListItem) -> Double? {
        guard let productID = manualItem.productID, let product = productsByID[productID] else {
            return nil
        }
        let qty = manualItem.quantityInBaseUnit ?? (product.baseUnit == .piece ? 1 : 500)
        guard qty > 0 else { return nil }
        guard let unitPrice = StorePriceEngine.resolveUnitPrice(
            productID: productID,
            variantID: manualItem.variantID,
            fridgeItems: fridgeItems,
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: settings.preferredStoreID
        ) else {
            return nil
        }
        return unitPrice * qty
    }

    func load() async {
        do {
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 30, to: start) ?? start

            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: start, to: end)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let variantsTask = productVariantRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let preparedTask = preparedDishRepository.fetchActive(householdID: householdID)
            async let manualTask = shoppingRepository.fetchManualItems(householdID: householdID)
            async let storesTask = storeRepository.fetchAll()
            async let storePricesTask = storePriceRepository.fetchAll(householdID: householdID)
            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)

            let (slots, recipes, products, variants, fridge, _, manual, loadedStores, loadedPrices, loadedSettings) = try await (
                slotsTask, recipesTask, productsTask, variantsTask, fridgeTask, preparedTask, manualTask, storesTask, storePricesTask, settingsTask
            )

            self.allProducts = products
            self.stores = loadedStores
            self.storePrices = loadedPrices
            self.settings = loadedSettings
            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.productsByID = productsByID
            self.variantsByID = Dictionary(uniqueKeysWithValues: variants.map { ($0.id, $0) })
            let recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            self.fridgeItems = fridge
            self.fridgeQuantityByProductID = ProductCatalogContextBuilder.fridgeQuantities(
                fridgeItems: fridge,
                productsByID: productsByID
            )
            self.frequentScoreByProductID = ProductCatalogContextBuilder.frequentScores(
                recipes: recipes,
                fridgeItems: fridge
            )
            self.fridgeByKey = Dictionary(
                fridge.filter { $0.deletedAt == nil }.map { (FridgeVariantKey(productID: $0.productID, variantID: $0.variantID), $0) },
                uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
            )

            self.calculation = ShoppingListCalculator.calculate(
                mealSlots: slots,
                recipesByID: recipesByID,
                productsByID: productsByID,
                fridgeItems: fridge,
                preparedDishes: [],
                manualItems: manual,
                variantsByID: self.variantsByID,
                storePrices: loadedPrices,
                preferredStoreID: loadedSettings.preferredStoreID
            )

            let activeRequirementIDs = Set(self.calculation.requirements.map(\.id))
            self.checkedRequirements = self.checkedRequirements.filter { activeRequirementIDs.contains($0.key) }
        } catch {
            errorMessage = "Не удалось рассчитать список покупок: \(error.localizedDescription)"
        }
    }

    func selectPreferredStore(_ storeID: UUID?) async {
        settings.preferredStoreID = storeID
        settings.updatedAt = Date()
        do {
            try await plannerSettingsRepository.save(settings)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func markRequirementPurchased(
        product: Product,
        variantID: UUID? = nil,
        quantityInBaseUnit: Double,
        totalPrice: Double,
        storeID: UUID? = nil
    ) {
        let keyID = variantID ?? product.id
        checkedRequirements[keyID] = PendingPurchase(
            product: product,
            variantID: variantID,
            quantityInBaseUnit: quantityInBaseUnit,
            totalPrice: totalPrice,
            storeID: storeID
        )
    }

    func uncheckRequirement(id: UUID) {
        checkedRequirements.removeValue(forKey: id)
    }

    func toggleRequirementQuickCheck(_ req: ShoppingRequirement) {
        if checkedRequirements[req.id] != nil {
            uncheckRequirement(id: req.id)
        } else {
            checkedRequirements[req.id] = PendingPurchase(
                product: req.product,
                variantID: req.variant?.id,
                quantityInBaseUnit: req.deficitInBaseUnit,
                totalPrice: req.estimatedTotalPrice ?? 0,
                storeID: settings.preferredStoreID
            )
        }
    }

    func buildCheckoutDraftItems() -> [CheckoutDraftItem] {
        var catalog: [CheckoutDraftItem] = []
        var textOnly: [CheckoutDraftItem] = []

        let reqsByID = Dictionary(uniqueKeysWithValues: calculation.requirements.map { ($0.id, $0) })
        for (reqID, pending) in checkedRequirements {
            let variant = pending.variantID.flatMap { variantsByID[$0] }
            let displayName = reqsByID[reqID]?.displayName
                ?? variant.map { "\(pending.product.name) · \($0.name)" }
                ?? pending.product.name
            catalog.append(
                CheckoutDraftItem(
                    id: reqID,
                    source: .requirement(id: reqID),
                    product: pending.product,
                    variant: variant,
                    displayName: displayName,
                    quantityInBaseUnit: pending.quantityInBaseUnit,
                    totalPrice: pending.totalPrice
                )
            )
        }

        for item in checkedManualItems {
            if let productID = item.productID, let product = productsByID[productID] {
                let variant = item.variantID.flatMap { variantsByID[$0] }
                let qty = item.quantityInBaseUnit ?? (product.baseUnit == .piece ? 1 : 500)
                let price = (item.purchasedPriceTotal ?? 0) > 0
                    ? (item.purchasedPriceTotal ?? 0)
                    : (estimatedPrice(for: item) ?? 0)
                catalog.append(
                    CheckoutDraftItem(
                        id: item.id,
                        source: .manual(item: item),
                        product: product,
                        variant: variant,
                        displayName: variant.map { "\(product.name) · \($0.name)" } ?? product.name,
                        quantityInBaseUnit: qty,
                        totalPrice: price
                    )
                )
            } else {
                textOnly.append(
                    CheckoutDraftItem(
                        id: item.id,
                        source: .manual(item: item),
                        product: nil,
                        variant: nil,
                        displayName: item.customName ?? "Позиция",
                        quantityInBaseUnit: 1,
                        totalPrice: 0
                    )
                )
            }
        }

        catalog.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        textOnly.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        return catalog + textOnly
    }

    func commitCheckout(items: [CheckoutDraftItem], storeID: UUID?) async {
        guard !items.isEmpty else { return }

        var fridgeUpdatesByKey: [FridgeVariantKey: FridgeItem] = [:]
        var storePriceUpdates: [StoreProductPrice] = []
        var workingStorePrices = storePrices
        var records: [PurchaseRecord] = []
        var manualIDsToDelete: [UUID] = []
        var reqIDsToClear: [UUID] = []
        let now = Date()

        for entry in items {
            switch entry.source {
            case .requirement(let id):
                reqIDsToClear.append(id)
            case .manual(let manualItem):
                manualIDsToDelete.append(manualItem.id)
            }

            guard let product = entry.product else { continue }
            let key = FridgeVariantKey(productID: product.id, variantID: entry.variant?.id)
            let existing = fridgeUpdatesByKey[key] ?? fridgeByKey[key]
            let result = CostAndDeductionEngine.completePurchase(
                householdID: householdID,
                product: product,
                purchasedQuantityInBaseUnit: entry.quantityInBaseUnit,
                totalPrice: entry.totalPrice,
                existingFridgeItem: existing,
                variantID: entry.variant?.id,
                purchasedAt: now
            )
            fridgeUpdatesByKey[key] = result.updatedFridgeItem
            records.append(result.purchaseRecord)

            if entry.totalPrice > 0,
               entry.quantityInBaseUnit > 0,
               let targetStoreID = storeID,
               let updatedPrice = StorePriceEngine.updatedStorePriceIfChanged(
                   householdID: householdID,
                   storeID: targetStoreID,
                   productID: product.id,
                   variantID: entry.variant?.id,
                   purchasedUnitPrice: entry.totalPrice / entry.quantityInBaseUnit,
                   existingStorePrices: workingStorePrices,
                   source: .manual,
                   now: now
               ) {
                storePriceUpdates.append(updatedPrice)
                workingStorePrices.removeAll { $0.id == updatedPrice.id }
                workingStorePrices.append(updatedPrice)
            }
        }

        do {
            if !fridgeUpdatesByKey.isEmpty {
                try await fridgeRepository.upsertBatch(Array(fridgeUpdatesByKey.values))
            }
            if !storePriceUpdates.isEmpty {
                try await storePriceRepository.upsertBatch(storePriceUpdates)
            }
            for record in records {
                try await purchaseHistoryRepository.recordPurchase(record)
            }
            for id in manualIDsToDelete {
                try await shoppingRepository.delete(id: id)
            }
            for id in reqIDsToClear {
                checkedRequirements.removeValue(forKey: id)
            }
            await load()
        } catch {
            errorMessage = "Ошибка переноса покупок: \(error.localizedDescription)"
        }
    }

    func commitCheckedPurchases() async {
        let purchasedManual = checkedManualItems
        guard checkedCount > 0 else { return }

        var fridgeUpdatesByKey: [FridgeVariantKey: FridgeItem] = [:]
        var storePriceUpdates: [StoreProductPrice] = []
        var workingStorePrices = storePrices
        var records: [PurchaseRecord] = []
        let now = Date()

        for pending in checkedRequirements.values {
            let key = FridgeVariantKey(productID: pending.product.id, variantID: pending.variantID)
            let existing = fridgeUpdatesByKey[key] ?? fridgeByKey[key]
            let result = CostAndDeductionEngine.completePurchase(
                householdID: householdID,
                product: pending.product,
                purchasedQuantityInBaseUnit: pending.quantityInBaseUnit,
                totalPrice: pending.totalPrice,
                existingFridgeItem: existing,
                variantID: pending.variantID,
                purchasedAt: now
            )
            fridgeUpdatesByKey[key] = result.updatedFridgeItem
            records.append(result.purchaseRecord)

            if pending.totalPrice > 0,
               pending.quantityInBaseUnit > 0,
               let targetStoreID = pending.storeID ?? settings.preferredStoreID,
               let updatedPrice = StorePriceEngine.updatedStorePriceIfChanged(
                   householdID: householdID,
                   storeID: targetStoreID,
                   productID: pending.product.id,
                   variantID: pending.variantID,
                   purchasedUnitPrice: pending.totalPrice / pending.quantityInBaseUnit,
                   existingStorePrices: workingStorePrices,
                   source: .manual,
                   now: now
               ) {
                storePriceUpdates.append(updatedPrice)
                workingStorePrices.removeAll { $0.id == updatedPrice.id }
                workingStorePrices.append(updatedPrice)
            }
        }

        for item in purchasedManual {
            if let productID = item.productID, let product = productsByID[productID] {
                let qty = item.quantityInBaseUnit ?? (product.baseUnit == .piece ? 1 : 500)
                let price = item.purchasedPriceTotal ?? 0
                let key = FridgeVariantKey(productID: product.id, variantID: item.variantID)
                let existing = fridgeUpdatesByKey[key] ?? fridgeByKey[key]
                let result = CostAndDeductionEngine.completePurchase(
                    householdID: householdID,
                    product: product,
                    purchasedQuantityInBaseUnit: qty,
                    totalPrice: price,
                    existingFridgeItem: existing,
                    variantID: item.variantID,
                    purchasedAt: now
                )
                fridgeUpdatesByKey[key] = result.updatedFridgeItem
                records.append(result.purchaseRecord)

                if price > 0,
                   qty > 0,
                   let targetStoreID = settings.preferredStoreID,
                   let updatedPrice = StorePriceEngine.updatedStorePriceIfChanged(
                       householdID: householdID,
                       storeID: targetStoreID,
                       productID: product.id,
                       variantID: item.variantID,
                       purchasedUnitPrice: price / qty,
                       existingStorePrices: workingStorePrices,
                       source: .manual,
                       now: now
                   ) {
                    storePriceUpdates.append(updatedPrice)
                    workingStorePrices.removeAll { $0.id == updatedPrice.id }
                    workingStorePrices.append(updatedPrice)
                }
            }
        }

        do {
            if !fridgeUpdatesByKey.isEmpty {
                try await fridgeRepository.upsertBatch(Array(fridgeUpdatesByKey.values))
            }
            if !storePriceUpdates.isEmpty {
                try await storePriceRepository.upsertBatch(storePriceUpdates)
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
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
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
