import Foundation

public struct ShoppingRequirement: Identifiable, Sendable, Equatable {
    public var id: UUID { variant?.id ?? product.id }
    public let product: Product
    public let variant: ProductVariant?
    public let neededInBaseUnit: Double
    public let availableInBaseUnit: Double
    public let deficitInBaseUnit: Double
    public let estimatedTotalPrice: Double?

    public var displayName: String {
        if let variant {
            return "\(product.name) (\(variant.name))"
        }
        return product.name
    }

    public init(
        product: Product,
        variant: ProductVariant? = nil,
        neededInBaseUnit: Double,
        availableInBaseUnit: Double,
        deficitInBaseUnit: Double,
        estimatedTotalPrice: Double?
    ) {
        self.product = product
        self.variant = variant
        self.neededInBaseUnit = neededInBaseUnit
        self.availableInBaseUnit = availableInBaseUnit
        self.deficitInBaseUnit = deficitInBaseUnit
        self.estimatedTotalPrice = estimatedTotalPrice
    }
}

public struct TasteReminder: Identifiable, Sendable, Equatable {
    public var id: UUID { product.id }
    public let product: Product
    public let unit: MeasurementUnit

    public init(product: Product, unit: MeasurementUnit) {
        self.product = product
        self.unit = unit
    }
}

public struct ShoppingCalculationResult: Sendable, Equatable {
    public let requirements: [ShoppingRequirement]
    public let tasteReminders: [TasteReminder]
    public let manualItems: [ShoppingListItem]

    public var hasMissingRequirementPrices: Bool {
        requirements.contains { ($0.estimatedTotalPrice ?? 0) <= 0 }
    }

    public var estimatedTotalCost: Double? {
        guard !requirements.isEmpty, !hasMissingRequirementPrices else { return nil }
        return requirements.compactMap(\.estimatedTotalPrice).reduce(0, +)
    }
}

/// Чистый детерминированный калькулятор списка покупок без мутируемых «резервов».
public enum ShoppingListCalculator {

    public static func calculate(
        mealSlots: [MealSlot],
        recipesByID: [UUID: Recipe],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        preparedDishes: [PreparedDish],
        manualItems: [ShoppingListItem],
        variantsByID: [UUID: ProductVariant] = [:],
        storePrices: [StoreProductPrice] = [],
        preferredStoreID: UUID? = nil
    ) -> ShoppingCalculationResult {
        var remainingFridge = fridgeItems
            .filter { $0.deletedAt == nil }
            .sorted { lhs, rhs in
                let lExp = lhs.expiresAt ?? .distantFuture
                let rExp = rhs.expiresAt ?? .distantFuture
                if lExp != rExp { return lExp < rExp }
                if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt < rhs.updatedAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        let originalFridge = remainingFridge

        // Сколько порций каждого рецепта уже готово в холодильнике
        var remainingPreparedByRecipe: [UUID: Int] = [:]
        for dish in preparedDishes where dish.deletedAt == nil && dish.remainingServings > 0 {
            remainingPreparedByRecipe[dish.recipeID, default: 0] += dish.remainingServings
        }

        var neededStrict: [FridgeVariantKey: Double] = [:]
        var neededAnyByProduct: [UUID: Double] = [:]
        var reminderByProduct: [UUID: MeasurementUnit] = [:]

        // Сортируем слоты по дате, чтобы готовые блюда в первую очередь закрывали ближайшие приёмы пищи
        let activeSlots = mealSlots
            .filter { $0.deletedAt == nil && $0.status == .planned }
            .sorted { $0.date < $1.date }

        for slot in activeSlots {
            if let recipeID = slot.recipeID {
                guard let recipe = recipesByID[recipeID], recipe.deletedAt == nil else {
                    continue
                }

                // Покрываем слот уже готовыми порциями в холодильнике, если они есть
                let alreadyPrepared = remainingPreparedByRecipe[recipeID, default: 0]
                let uncoveredServings: Int
                if alreadyPrepared >= slot.servings {
                    remainingPreparedByRecipe[recipeID] = alreadyPrepared - slot.servings
                    uncoveredServings = 0
                } else {
                    remainingPreparedByRecipe[recipeID] = 0
                    uncoveredServings = slot.servings - alreadyPrepared
                }

                guard uncoveredServings > 0 else { continue }

                let scale = Double(uncoveredServings) / Double(max(1, recipe.baseServings))

                for ingredient in recipe.ingredients where !ingredient.isOptional {
                    guard let product = productsByID[ingredient.productID], product.deletedAt == nil else {
                        continue
                    }

                    if let exactBaseQty = UnitConverter.toBaseUnit(
                        quantity: ingredient.quantity * scale,
                        from: ingredient.unit,
                        expectedBaseUnit: product.baseUnit,
                        gramsPerPiece: product.gramsPerPiece,
                        gramsPerPackage: product.gramsPerPackage
                    ) {
                        if let variantID = ingredient.variantID {
                            let key = FridgeVariantKey(productID: product.id, variantID: variantID)
                            neededStrict[key, default: 0] += exactBaseQty
                        } else {
                            neededAnyByProduct[product.id, default: 0] += exactBaseQty
                        }
                    } else if !ingredient.unit.isExact || ingredient.unit.isSpoon || ingredient.unit.isPackage || ingredient.unit == .piece {
                        if reminderByProduct[product.id] == nil {
                            reminderByProduct[product.id] = ingredient.unit
                        }
                    }
                }
            } else if let productID = slot.productID,
                      let qty = slot.productQuantityInBaseUnit,
                      qty > 0,
                      let product = productsByID[productID],
                      product.deletedAt == nil {
                neededAnyByProduct[product.id, default: 0] += qty
            }
        }

        var requirements: [ShoppingRequirement] = []

        // 1. Сначала покрываем строгие потребности по конкретному variantID и резервируем их из пула
        for (key, needed) in neededStrict {
            guard let product = productsByID[key.productID], let variantID = key.variantID else { continue }
            let variant = variantsByID[variantID]
            let matchingIndices = remainingFridge.indices.filter {
                remainingFridge[$0].productID == key.productID && remainingFridge[$0].variantID == variantID
            }
            let available = matchingIndices.reduce(0) { $0 + max(0, remainingFridge[$1].quantityInBaseUnit) }
            let deficit = max(0, needed - available)

            var toReserve = min(needed, available)
            for idx in matchingIndices where toReserve > 0.0001 {
                let taken = min(remainingFridge[idx].quantityInBaseUnit, toReserve)
                remainingFridge[idx].quantityInBaseUnit = max(0, remainingFridge[idx].quantityInBaseUnit - taken)
                toReserve -= taken
            }

            if deficit > 0.0001 {
                let pricePerBase = StorePriceEngine.resolveUnitPrice(
                    productID: key.productID,
                    variantID: variantID,
                    fridgeItems: originalFridge,
                    variantsByID: variantsByID,
                    storePrices: storePrices,
                    preferredStoreID: preferredStoreID
                )
                requirements.append(
                    ShoppingRequirement(
                        product: product,
                        variant: variant,
                        neededInBaseUnit: needed,
                        availableInBaseUnit: available,
                        deficitInBaseUnit: deficit,
                        estimatedTotalPrice: pricePerBase.map { $0 * deficit }
                    )
                )
            }
        }

        // 2. Затем оставшиеся остатки любых вариантов продукта закрывают потребности «Любое»
        for (productID, needed) in neededAnyByProduct {
            guard let product = productsByID[productID] else { continue }
            let matchingIndices = remainingFridge.indices.filter {
                remainingFridge[$0].productID == productID
            }
            let available = matchingIndices.reduce(0) { $0 + max(0, remainingFridge[$1].quantityInBaseUnit) }
            let deficit = max(0, needed - available)

            if deficit > 0.0001 {
                let pricePerBase = StorePriceEngine.resolveUnitPrice(
                    productID: productID,
                    variantID: nil,
                    fridgeItems: originalFridge,
                    variantsByID: variantsByID,
                    storePrices: storePrices,
                    preferredStoreID: preferredStoreID
                )
                requirements.append(
                    ShoppingRequirement(
                        product: product,
                        variant: nil,
                        neededInBaseUnit: needed,
                        availableInBaseUnit: available,
                        deficitInBaseUnit: deficit,
                        estimatedTotalPrice: pricePerBase.map { $0 * deficit }
                    )
                )
            }
        }

        requirements.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }

        var reminders: [TasteReminder] = []
        for (productID, unit) in reminderByProduct {
            if requirements.contains(where: { $0.product.id == productID }) {
                continue
            }
            let available = originalFridge
                .filter { $0.productID == productID }
                .reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }
            if available <= 0.0001, let product = productsByID[productID] {
                reminders.append(TasteReminder(product: product, unit: unit))
            }
        }
        reminders.sort { $0.product.name.localizedCaseInsensitiveCompare($1.product.name) == .orderedAscending }

        let activeManual = manualItems.filter { $0.deletedAt == nil && $0.isManual }

        return ShoppingCalculationResult(
            requirements: requirements,
            tasteReminders: reminders,
            manualItems: activeManual
        )
    }
}
