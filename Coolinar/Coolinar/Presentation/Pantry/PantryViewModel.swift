import Foundation
import Observation

enum PantrySegment: String, CaseIterable, Identifiable {
    case preparedDishes = "Готовые блюда"
    case products = "Продукты"

    var id: String { rawValue }
}

struct PreparedDishDisplayItem: Identifiable, Equatable {
    let dish: PreparedDish
    let recipeTitle: String
    let recipeCategory: RecipeCategory

    var id: UUID { dish.id }
}

struct FridgeProductDisplayItem: Identifiable, Equatable {
    let fridgeItem: FridgeItem
    let product: Product

    var id: UUID { fridgeItem.id }

    var formattedQuantity: String {
        UnitConverter.formatBaseQuantity(fridgeItem.quantityInBaseUnit, baseUnit: product.baseUnit)
    }

    var formattedUnitPrice: String? {
        guard let pricePerBase = fridgeItem.lastPricePerBaseUnit, pricePerBase > 0 else { return nil }
        switch product.baseUnit {
        case .gram:
            return "\(Int((pricePerBase * 1000).rounded())) ₽/кг"
        case .milliliter:
            return "\(Int((pricePerBase * 1000).rounded())) ₽/л"
        case .piece:
            return "\(Int(pricePerBase.rounded())) ₽/шт"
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

@Observable
final class PantryViewModel {
    private let householdID: UUID
    private let productRepository: ProductRepository
    private let fridgeRepository: FridgeRepository
    private let preparedDishRepository: PreparedDishRepository
    private let recipeRepository: RecipeRepository

    var selectedSegment: PantrySegment = .products
    var searchText: String = ""
    var selectedCategory: ProductCategory?
    var onlyExpiringSoon: Bool = false

    private(set) var preparedDishes: [PreparedDishDisplayItem] = []
    private(set) var fridgeProducts: [FridgeProductDisplayItem] = []
    private(set) var allProducts: [Product] = []
    private(set) var isLoading = false
    private(set) var lastRemovedItem: (item: FridgeItem, name: String)?
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.householdID = dependencies.currentHouseholdID
        self.productRepository = dependencies.productRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.preparedDishRepository = dependencies.preparedDishRepository
        self.recipeRepository = dependencies.recipeRepository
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
            let matchesSearch = query.isEmpty || item.product.name.localizedCaseInsensitiveContains(query)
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
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let dishesTask = preparedDishRepository.fetchActive(householdID: householdID)
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)

            let (products, fridge, dishes, recipes) = try await (productsTask, fridgeTask, dishesTask, recipesTask)
            self.allProducts = products

            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            let recipesByID = Dictionary(uniqueKeysWithValues: recipes.map { ($0.id, $0) })

            self.fridgeProducts = fridge.compactMap { item in
                guard item.quantityInBaseUnit > 0, let product = productsByID[item.productID] else { return nil }
                return FridgeProductDisplayItem(fridgeItem: item, product: product)
            }

            if let selectedCategory, !availableCategories.contains(selectedCategory) {
                self.selectedCategory = nil
            }
            if onlyExpiringSoon && expiringCount == 0 {
                self.onlyExpiringSoon = false
            }

            self.preparedDishes = dishes.compactMap { dish in
                guard let recipe = recipesByID[dish.recipeID] else { return nil }
                return PreparedDishDisplayItem(
                    dish: dish,
                    recipeTitle: recipe.title,
                    recipeCategory: recipe.category
                )
            }
        } catch {
            errorMessage = "Не удалось загрузить запасы: \(error.localizedDescription)"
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

    func addOneServing(for item: PreparedDishDisplayItem) async {
        var updated = item.dish
        updated.remainingServings += 1
        updated.cookedServings = max(updated.cookedServings, updated.remainingServings)
        updated.updatedAt = Date()
        do {
            try await preparedDishRepository.save(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func finishPreparedDish(_ item: PreparedDishDisplayItem) async {
        var updated = item.dish
        updated.remainingServings = 0
        updated.updatedAt = Date()
        do {
            try await preparedDishRepository.save(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func upsertFridgeItem(
        product: Product,
        quantity: Double,
        unit: MeasurementUnit,
        totalPrice: Double?,
        expiresAt: Date? = nil
    ) async {
        guard let qtyInBase = UnitConverter.toBaseUnit(
            quantity: quantity,
            from: unit,
            expectedBaseUnit: product.baseUnit
        ), qtyInBase > 0 else {
            return
        }

        let pricePerBase = totalPrice.flatMap { $0 > 0 ? $0 / qtyInBase : nil }
        let existing = fridgeProducts.first(where: { $0.product.id == product.id })?.fridgeItem

        var updated = existing ?? FridgeItem(
            householdID: householdID,
            productID: product.id,
            quantityInBaseUnit: 0,
            lastPricePerBaseUnit: nil,
            expiresAt: expiresAt
        )
        if existing != nil {
            updated.quantityInBaseUnit += qtyInBase
        } else {
            updated.quantityInBaseUnit = qtyInBase
        }
        if let pricePerBase {
            updated.lastPricePerBaseUnit = pricePerBase
        }
        if let expiresAt {
            updated.expiresAt = expiresAt
        }
        updated.updatedAt = Date()

        do {
            try await fridgeRepository.upsert(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setExactQuantity(
        for item: FridgeProductDisplayItem,
        newQuantity: Double,
        unit: MeasurementUnit,
        unitPricePerDisplayUnit: Double?,
        expiresAt: Date?
    ) async {
        guard let qtyInBase = UnitConverter.toBaseUnit(
            quantity: newQuantity,
            from: unit,
            expectedBaseUnit: item.product.baseUnit
        ) else { return }

        var updated = item.fridgeItem
        updated.quantityInBaseUnit = max(0, qtyInBase)
        if let unitPricePerDisplayUnit, unitPricePerDisplayUnit >= 0 {
            let oneUnitInBase = UnitConverter.toBaseUnit(quantity: 1, from: unit, expectedBaseUnit: item.product.baseUnit) ?? 1
            updated.lastPricePerBaseUnit = unitPricePerDisplayUnit / oneUnitInBase
        }
        updated.expiresAt = expiresAt
        updated.updatedAt = Date()

        do {
            try await fridgeRepository.upsert(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeFromFridge(_ item: FridgeProductDisplayItem, allowUndo: Bool = true) async {
        if allowUndo {
            lastRemovedItem = (item.fridgeItem, item.product.name)
        } else {
            lastRemovedItem = nil
        }

        var updated = item.fridgeItem
        updated.quantityInBaseUnit = 0
        updated.updatedAt = Date()
        do {
            try await fridgeRepository.upsert(updated)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func undoLastRemoval() async {
        guard let removed = lastRemovedItem else { return }
        lastRemovedItem = nil
        var restored = removed.item
        restored.updatedAt = Date()
        do {
            try await fridgeRepository.upsert(restored)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func dismissUndo() {
        lastRemovedItem = nil
    }

    func createCustomProduct(name: String, category: ProductCategory, baseUnit: BaseUnit) async -> Product? {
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
            defaultDisplayUnit: displayUnit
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
