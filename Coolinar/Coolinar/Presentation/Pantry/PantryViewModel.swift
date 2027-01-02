import Foundation
import Observation
import SwiftUI

struct FridgeProductDisplayItem: Identifiable, Hashable {
    let fridgeItem: FridgeItem
    let product: Product
    let variant: ProductVariant?

    init(fridgeItem: FridgeItem, product: Product, variant: ProductVariant? = nil) {
        self.fridgeItem = fridgeItem
        self.product = product
        self.variant = variant
    }

    var id: UUID { fridgeItem.id }

    var displayName: String {
        if let variant {
            return "\(product.name) · \(variant.name)"
        }
        return product.name
    }

    var formattedQuantity: String {
        UnitConverter.formatBaseQuantity(fridgeItem.quantityInBaseUnit, baseUnit: product.baseUnit)
    }

    var formattedUnitPrice: String? {
        guard let pricePerBase = fridgeItem.lastPricePerBaseUnit, pricePerBase > 0 else { return nil }
        switch product.baseUnit {
        case .gram:
            return "\(Int((pricePerBase * 1000).rounded())) \(CoolinarCurrency.currentSymbol)/кг"
        case .milliliter:
            return "\(Int((pricePerBase * 1000).rounded())) \(CoolinarCurrency.currentSymbol)/л"
        case .piece:
            return "\(Int(pricePerBase.rounded())) \(CoolinarCurrency.currentSymbol)/шт"
        }
    }

    var daysUntilExpiration: Int? {
        guard let expiresAt = fridgeItem.expiresAt else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let target = calendar.startOfDay(for: expiresAt)
        return calendar.dateComponents([.day], from: today, to: target).day
    }

    var isExpired: Bool {
        (daysUntilExpiration ?? 1) < 0
    }

    var isExpiringSoon: Bool {
        guard let days = daysUntilExpiration else { return false }
        return days >= 0 && days <= 3
    }

    var expirationBadgeText: String? {
        guard let days = daysUntilExpiration else { return nil }
        if days < 0 { return "Истёк" }
        if days == 0 { return "Сегодня" }
        if days == 1 { return "Завтра" }
        if days <= 3 { return "Через \(days) дн." }
        return nil
    }
}

enum PantryRemovalKind: Equatable {
    case removed
    case finished
    case spoiled(wasteRecordID: UUID)
}

struct PantryRemovalBanner: Equatable {
    let item: FridgeItem
    let product: Product
    let kind: PantryRemovalKind
    var addedToShopping: Bool = false
    var createdShoppingItemID: UUID? = nil
    var shoppingQuantityNote: String? = nil
}

@Observable
final class PantryViewModel {
    private let householdID: UUID
    private let productRepository: ProductRepository
    private let productVariantRepository: ProductVariantRepository
    private let fridgeRepository: FridgeRepository
    private let wasteRepository: WasteRepository
    private let shoppingRepository: ShoppingRepository
    private let mealPlanRepository: MealPlanRepository
    private let recipeRepository: RecipeRepository
    private let storeRepository: StoreRepository
    private let storePriceRepository: StorePriceRepository
    private let plannerSettingsRepository: PlannerSettingsRepository
    private let onFridgeChanged: () async -> Void

    var searchText: String = ""
    var selectedCategory: ProductCategory?
    var onlyExpiringSoon: Bool = false

    private(set) var fridgeProducts: [FridgeProductDisplayItem] = []
    private var allFridgeItems: [FridgeItem] = []
    private(set) var allProducts: [Product] = []
    private(set) var fridgeQuantityByProductID: [UUID: String] = [:]
    private(set) var frequentScoreByProductID: [UUID: Int] = [:]
    private(set) var allVariants: [ProductVariant] = []
    private(set) var variantsByID: [UUID: ProductVariant] = [:]
    private(set) var variantsByProductID: [UUID: [ProductVariant]] = [:]
    private(set) var stores: [Store] = []
    private(set) var storePrices: [StoreProductPrice] = []
    private(set) var preferredStoreID: UUID?
    private(set) var isLoading = false
    private(set) var lastRemovedBanner: PantryRemovalBanner?
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.householdID = dependencies.currentHouseholdID
        self.productRepository = dependencies.productRepository
        self.productVariantRepository = dependencies.productVariantRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.wasteRepository = dependencies.wasteRepository
        self.shoppingRepository = dependencies.shoppingRepository
        self.mealPlanRepository = dependencies.mealPlanRepository
        self.recipeRepository = dependencies.recipeRepository
        self.storeRepository = dependencies.storeRepository
        self.storePriceRepository = dependencies.storePriceRepository
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
        self.onFridgeChanged = {
            await dependencies.rescheduleExpirationNotifications()
        }
    }

    /// Только те категории, продукты которых реально есть в холодильнике.
    var availableCategories: [ProductCategory] {
        let present = Set(fridgeProducts.map { $0.product.category })
        return ProductCategory.allCases.filter { present.contains($0) }
    }

    var expiringCount: Int {
        fridgeProducts.filter { $0.isExpired || $0.isExpiringSoon }.count
    }

    var filteredFridgeProducts: [FridgeProductDisplayItem] {
        fridgeProducts.filter { item in
            let matchesCategory = selectedCategory == nil || item.product.category == selectedCategory
            let matchesExpiring = !onlyExpiringSoon || item.isExpired || item.isExpiringSoon
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty ||
                item.product.name.matchesCoolinarSearch(query) ||
                (item.variant?.name.matchesCoolinarSearch(query) == true) ||
                (item.product.nameEn?.matchesCoolinarSearch(query) == true)
            return matchesCategory && matchesExpiring && matchesSearch
        }
    }

    var groupedFridgeProducts: [(category: ProductCategory, items: [FridgeProductDisplayItem])] {
        let grouped = Dictionary(grouping: filteredFridgeProducts, by: { $0.product.category })
        return ProductCategory.allCases.compactMap { category in
            guard let items = grouped[category], !items.isEmpty else { return nil }
            return (category, items.sorted { $0.product.name.localizedCaseInsensitiveCompare($1.product.name) == .orderedAscending })
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        do {
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let variantsTask = productVariantRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let storesTask = storeRepository.fetchAll()
            async let storePricesTask = storePriceRepository.fetchAll(householdID: householdID)
            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)

            let (products, variants, fridge, recipes, loadedStores, loadedPrices, settings) = try await (
                productsTask, variantsTask, fridgeTask, recipesTask, storesTask, storePricesTask, settingsTask
            )
            self.allProducts = products
            self.allVariants = variants
            self.variantsByID = Dictionary(uniqueKeysWithValues: variants.map { ($0.id, $0) })
            self.variantsByProductID = Dictionary(grouping: variants, by: \.productID)
            self.stores = loadedStores
            self.storePrices = loadedPrices
            self.preferredStoreID = settings.preferredStoreID

            self.allFridgeItems = fridge
            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.fridgeQuantityByProductID = ProductCatalogContextBuilder.fridgeQuantities(
                fridgeItems: fridge,
                productsByID: productsByID
            )
            self.frequentScoreByProductID = ProductCatalogContextBuilder.frequentScores(
                recipes: recipes,
                fridgeItems: fridge
            )

            self.fridgeProducts = fridge.compactMap { item in
                guard item.quantityInBaseUnit > 0, let product = productsByID[item.productID] else { return nil }
                let variant = item.variantID.flatMap { self.variantsByID[$0] }
                return FridgeProductDisplayItem(fridgeItem: item, product: product, variant: variant)
            }

            if let selectedCategory, !availableCategories.contains(selectedCategory) {
                self.selectedCategory = nil
            }
            if onlyExpiringSoon && expiringCount == 0 {
                self.onlyExpiringSoon = false
            }
        } catch {
            errorMessage = "Не удалось загрузить запасы: \(error.localizedDescription)"
        }
    }

    private func activeFridgeItem(productID: UUID, variantID: UUID?) -> FridgeItem? {
        allFridgeItems
            .filter { $0.deletedAt == nil && $0.productID == productID && $0.variantID == variantID }
            .max(by: { $0.updatedAt < $1.updatedAt })
    }

    private func applyOptimisticRemoval(itemID: UUID, productID: UUID) {
        fridgeProducts.removeAll { $0.id == itemID }
        if let idx = allFridgeItems.firstIndex(where: { $0.id == itemID }) {
            allFridgeItems[idx].quantityInBaseUnit = 0
            allFridgeItems[idx].updatedAt = Date()
        }
        let remainingForProduct = fridgeProducts.filter { $0.product.id == productID }
        if remainingForProduct.isEmpty {
            fridgeQuantityByProductID.removeValue(forKey: productID)
        } else {
            let total = remainingForProduct.reduce(0.0) { $0 + $1.fridgeItem.quantityInBaseUnit }
            if let baseUnit = remainingForProduct.first?.product.baseUnit {
                fridgeQuantityByProductID[productID] = UnitConverter.formatBaseQuantity(total, baseUnit: baseUnit)
            }
        }
        if let selectedCategory, !availableCategories.contains(selectedCategory) {
            self.selectedCategory = nil
        }
        if onlyExpiringSoon && expiringCount == 0 {
            self.onlyExpiringSoon = false
        }
    }

    private func resolveEffectivePriceStoreID(_ requestedStoreID: UUID?) -> UUID? {
        requestedStoreID ?? preferredStoreID ?? stores.first(where: \.isActive)?.id ?? stores.first?.id
    }

    func saveManualPrice(
        product: Product,
        variantID: UUID? = nil,
        pricePerBaseUnit: Double,
        priceStoreID: UUID? = nil
    ) async -> Bool {
        guard pricePerBaseUnit > 0 else { return false }
        let now = Date()
        let effectiveStoreID = resolveEffectivePriceStoreID(priceStoreID)
        do {
            if let storeID = effectiveStoreID,
               let updatedStorePrice = StorePriceEngine.updatedStorePriceIfChanged(
                   householdID: householdID,
                   storeID: storeID,
                   productID: product.id,
                   variantID: variantID,
                   purchasedUnitPrice: pricePerBaseUnit,
                   existingStorePrices: storePrices,
                   source: .manual,
                   now: now
               ) {
                try await storePriceRepository.upsert(updatedStorePrice)
            }

            if var existing = activeFridgeItem(productID: product.id, variantID: variantID) {
                existing.lastPricePerBaseUnit = pricePerBaseUnit
                existing.updatedAt = now
                try await fridgeRepository.upsert(existing)
            }

            await load()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func upsertFridgeItem(
        product: Product,
        variantID: UUID? = nil,
        quantity: Double,
        unit: MeasurementUnit,
        pricePerBaseUnit: Double?,
        priceStoreID: UUID? = nil,
        expiresAt: Date? = nil
    ) async {
        let qtyInBase = UnitConverter.toBaseUnit(
            quantity: quantity,
            from: unit,
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? 0

        guard qtyInBase > 0 else {
            if let pricePerBaseUnit, pricePerBaseUnit > 0 {
                _ = await saveManualPrice(
                    product: product,
                    variantID: variantID,
                    pricePerBaseUnit: pricePerBaseUnit,
                    priceStoreID: priceStoreID
                )
            }
            return
        }

        let existing = activeFridgeItem(productID: product.id, variantID: variantID)

        var updated = existing ?? FridgeItem(
            householdID: householdID,
            productID: product.id,
            variantID: variantID,
            quantityInBaseUnit: 0,
            lastPricePerBaseUnit: nil,
            expiresAt: expiresAt
        )
        if existing != nil {
            updated.quantityInBaseUnit += qtyInBase
        } else {
            updated.quantityInBaseUnit = qtyInBase
        }
        if let pricePerBaseUnit, pricePerBaseUnit > 0 {
            updated.lastPricePerBaseUnit = pricePerBaseUnit
        }
        if let expiresAt {
            updated.expiresAt = expiresAt
        }
        let now = Date()
        updated.updatedAt = now

        do {
            try await fridgeRepository.upsert(updated)
            if let pricePerBaseUnit, pricePerBaseUnit > 0,
               let storeID = resolveEffectivePriceStoreID(priceStoreID),
               let updatedStorePrice = StorePriceEngine.updatedStorePriceIfChanged(
                   householdID: householdID,
                   storeID: storeID,
                   productID: product.id,
                   variantID: variantID,
                   purchasedUnitPrice: pricePerBaseUnit,
                   existingStorePrices: storePrices,
                   source: .manual,
                   now: now
               ) {
                try await storePriceRepository.upsert(updatedStorePrice)
            }
            await load()
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setExactQuantity(
        for item: FridgeProductDisplayItem,
        variantID: UUID? = nil,
        newQuantity: Double,
        unit: MeasurementUnit,
        pricePerBaseUnit: Double?,
        priceStoreID: UUID? = nil,
        expiresAt: Date?
    ) async {
        guard let qtyInBase = UnitConverter.toBaseUnit(
            quantity: newQuantity,
            from: unit,
            expectedBaseUnit: item.product.baseUnit,
            gramsPerPiece: item.product.gramsPerPiece,
            gramsPerPackage: item.product.gramsPerPackage
        ) else { return }

        var updated = item.fridgeItem
        updated.variantID = variantID
        updated.quantityInBaseUnit = max(0, qtyInBase)
        if let pricePerBaseUnit, pricePerBaseUnit >= 0 {
            updated.lastPricePerBaseUnit = pricePerBaseUnit
        }
        updated.expiresAt = expiresAt
        let now = Date()
        updated.updatedAt = now

        do {
            try await fridgeRepository.upsert(updated)
            if let pricePerBaseUnit, pricePerBaseUnit > 0,
               let storeID = resolveEffectivePriceStoreID(priceStoreID),
               let updatedStorePrice = StorePriceEngine.updatedStorePriceIfChanged(
                   householdID: householdID,
                   storeID: storeID,
                   productID: item.product.id,
                   variantID: variantID,
                   purchasedUnitPrice: pricePerBaseUnit,
                   existingStorePrices: storePrices,
                   source: .manual,
                   now: now
               ) {
                try await storePriceRepository.upsert(updatedStorePrice)
            }
            await load()
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createVariant(
        for product: Product,
        name: String,
        brand: String? = nil,
        caloriesPer100: Double? = nil,
        proteinPer100: Double? = nil,
        fatPer100: Double? = nil,
        carbsPer100: Double? = nil
    ) async -> ProductVariant? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let trimmedBrand = brand?.trimmingCharacters(in: .whitespacesAndNewlines)
        let variant = ProductVariant(
            householdID: householdID,
            productID: product.id,
            name: trimmed,
            brand: (trimmedBrand?.isEmpty == true) ? nil : trimmedBrand,
            caloriesPer100: caloriesPer100,
            proteinPer100: proteinPer100,
            fatPer100: fatPer100,
            carbsPer100: carbsPer100
        )
        do {
            try await productVariantRepository.save(variant)
            await load()
            return variant
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func toggleDefaultVariant(_ variant: ProductVariant) async {
        let nextID: UUID? = variant.isDefaultChoice ? nil : variant.id
        do {
            try await productVariantRepository.setDefaultChoice(
                variantID: nextID,
                forProductID: variant.productID,
                householdID: householdID
            )
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteVariant(_ variant: ProductVariant) async {
        guard variant.householdID != nil else { return }
        do {
            try await productVariantRepository.delete(id: variant.id)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func adjustQuantity(for item: FridgeProductDisplayItem, direction: Int) async {
        let updated = CostAndDeductionEngine.quickAdjustFridgeItem(
            item.fridgeItem,
            baseUnit: item.product.baseUnit,
            direction: direction
        )

        do {
            try await fridgeRepository.upsert(updated)
            if updated.quantityInBaseUnit <= 0 {
                lastRemovedBanner = PantryRemovalBanner(
                    item: item.fridgeItem,
                    product: item.product,
                    kind: .finished
                )
            }
            await load()
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func markItemFinished(_ item: FridgeProductDisplayItem, allowUndo: Bool = true) async {
        let banner = allowUndo
            ? PantryRemovalBanner(item: item.fridgeItem, product: item.product, kind: .finished)
            : nil
        withAnimation(.snappy(duration: 0.28)) {
            lastRemovedBanner = banner
            applyOptimisticRemoval(itemID: item.id, productID: item.product.id)
        }

        var updated = item.fridgeItem
        updated.quantityInBaseUnit = 0
        updated.updatedAt = Date()

        do {
            try await fridgeRepository.upsert(updated)
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }

    func addRemovedItemToShoppingList() async {
        guard let banner = lastRemovedBanner, !banner.addedToShopping else { return }

        do {
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 30, to: start) ?? start

            async let slotsTask = mealPlanRepository.fetchSlots(householdID: householdID, from: start, to: end)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let manualTask = shoppingRepository.fetchManualItems(householdID: householdID)

            let (slots, recipes, currentFridge, existingItems) = try await (slotsTask, recipesTask, fridgeTask, manualTask)
            let recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })
            let productsByID = Dictionary(uniqueKeysWithValues: allProducts.map { ($0.id, $0) })

            let calculation = ShoppingListCalculator.calculate(
                mealSlots: slots,
                recipesByID: recipesByID,
                productsByID: productsByID,
                fridgeItems: currentFridge,
                preparedDishes: [],
                manualItems: existingItems,
                variantsByID: variantsByID,
                storePrices: storePrices,
                preferredStoreID: preferredStoreID
            )

            // 1. Если продукт уже попал в автодефицит из-за запланированных блюд,
            // не создаём дублирующую ручную строку — в Покупках уже нужное количество.
            if let deficitReq = calculation.requirements.first(where: { req in
                req.product.id == banner.product.id &&
                (req.variant?.id == banner.item.variantID || banner.item.variantID == nil)
            }) {
                lastRemovedBanner?.addedToShopping = true
                lastRemovedBanner?.createdShoppingItemID = nil
                lastRemovedBanner?.shoppingQuantityNote = UnitConverter.formatBaseQuantity(
                    deficitReq.deficitInBaseUnit,
                    baseUnit: banner.product.baseUnit
                )
                return
            }

            // 2. Если товар уже был в ручных покупках раньше — не дублируем и не удалим его при «Отменить».
            let alreadyPresent = existingItems.contains {
                $0.deletedAt == nil &&
                !$0.isPurchased &&
                $0.productID == banner.product.id &&
                $0.variantID == banner.item.variantID
            }
            if alreadyPresent {
                lastRemovedBanner?.addedToShopping = true
                lastRemovedBanner?.createdShoppingItemID = nil
                return
            }

            let defaults = CostAndDeductionEngine.defaultRestockQuantity(for: banner.product.baseUnit)
            let restockQty = max(banner.item.quantityInBaseUnit, defaults.quantityInBaseUnit)
            let displayUnit = banner.product.defaultDisplayUnit
            let newItem = ShoppingListItem(
                householdID: householdID,
                productID: banner.product.id,
                variantID: banner.item.variantID,
                customName: banner.product.name,
                quantityInBaseUnit: restockQty,
                displayUnit: displayUnit,
                isManual: true
            )
            try await shoppingRepository.save(newItem)
            lastRemovedBanner?.addedToShopping = true
            lastRemovedBanner?.createdShoppingItemID = newItem.id
            lastRemovedBanner?.shoppingQuantityNote = UnitConverter.formatBaseQuantity(
                restockQty,
                baseUnit: banner.product.baseUnit
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeFromFridge(_ item: FridgeProductDisplayItem, allowUndo: Bool = true) async {
        let banner = allowUndo
            ? PantryRemovalBanner(item: item.fridgeItem, product: item.product, kind: .removed)
            : nil
        withAnimation(.snappy(duration: 0.28)) {
            lastRemovedBanner = banner
            applyOptimisticRemoval(itemID: item.id, productID: item.product.id)
        }

        var updated = item.fridgeItem
        updated.quantityInBaseUnit = 0
        updated.updatedAt = Date()
        do {
            try await fridgeRepository.upsert(updated)
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }

    func markItemSpoiled(_ item: FridgeProductDisplayItem, reason: WasteReason? = nil, allowUndo: Bool = true) async {
        let now = Date()
        let wasteRecord = CostAndDeductionEngine.makeWasteRecord(
            householdID: householdID,
            product: item.product,
            fridgeItem: item.fridgeItem,
            reason: reason,
            wastedAt: now
        )
        let banner = allowUndo
            ? PantryRemovalBanner(item: item.fridgeItem, product: item.product, kind: .spoiled(wasteRecordID: wasteRecord.id))
            : nil
        withAnimation(.snappy(duration: 0.28)) {
            lastRemovedBanner = banner
            applyOptimisticRemoval(itemID: item.id, productID: item.product.id)
        }

        var updated = item.fridgeItem
        updated.quantityInBaseUnit = 0
        updated.updatedAt = now

        do {
            try await wasteRepository.recordWaste(wasteRecord)
            try await fridgeRepository.upsert(updated)
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }

    func undoLastRemoval() async {
        guard let banner = lastRemovedBanner else { return }
        lastRemovedBanner = nil
        var restored = banner.item
        restored.updatedAt = Date()
        do {
            if case .spoiled(let wasteID) = banner.kind {
                try await wasteRepository.delete(id: wasteID)
            }
            if let createdShoppingID = banner.createdShoppingItemID {
                try await shoppingRepository.delete(id: createdShoppingID)
            }
            try await fridgeRepository.upsert(restored)
            await load()
            await onFridgeChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func dismissUndo() {
        lastRemovedBanner = nil
    }

    func createCustomProduct(
        name: String,
        category: ProductCategory,
        baseUnit: BaseUnit,
        caloriesPer100: Double? = nil,
        proteinPer100: Double? = nil,
        fatPer100: Double? = nil,
        carbsPer100: Double? = nil,
        gramsPerPiece: Double? = nil
    ) async -> Product? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let displayUnit: MeasurementUnit = switch baseUnit {
        case .gram: .kilogram
        case .milliliter: .liter
        case .piece: .piece
        }

        let product = Product(
            householdID: householdID,
            name: trimmed,
            category: category,
            baseUnit: baseUnit,
            defaultDisplayUnit: displayUnit,
            caloriesPer100: caloriesPer100,
            proteinPer100: proteinPer100,
            fatPer100: fatPer100,
            carbsPer100: carbsPer100,
            gramsPerPiece: gramsPerPiece
        )

        do {
            try await productRepository.save(product)
            await load()
            return product
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
