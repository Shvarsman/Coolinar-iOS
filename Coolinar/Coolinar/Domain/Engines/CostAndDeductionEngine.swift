import Foundation

public enum RecipeAvailability: Sendable, Equatable {
    case readyToCook
    case missingIngredients(count: Int)
}

public struct RecipeCostEstimate: Sendable, Equatable {
    public let totalCost: Double?
    public let costPerServing: Double?
    public let hasMissingPrices: Bool
    public let availability: RecipeAvailability
}

public struct CookBatchResult: Sendable, Equatable {
    public let updatedFridgeItems: [FridgeItem]
    public let preparedDish: PreparedDish
}

public struct PurchaseCompletionResult: Sendable, Equatable {
    public let updatedFridgeItem: FridgeItem
    public let purchaseRecord: PurchaseRecord
}

public struct FridgeVariantKey: Hashable, Sendable {
    public let productID: UUID
    public let variantID: UUID?

    public init(productID: UUID, variantID: UUID? = nil) {
        self.productID = productID
        self.variantID = variantID
    }
}

/// Движок расчёта себестоимости, списания продуктов при готовке и оприходования покупок.
public enum CostAndDeductionEngine {

    /// Возвращает активные остатки для `(productID, variantID)`, отсортированные по ближайшему сроку годности.
    /// При `variantID == nil` («Любое») возвращаются все активные записи этого базового продукта.
    private static func sortedActiveFridgeItems(
        productID: UUID,
        variantID: UUID?,
        from items: [FridgeItem]
    ) -> [FridgeItem] {
        items
            .filter { item in
                guard item.deletedAt == nil, item.productID == productID else { return false }
                if let variantID {
                    return item.variantID == variantID
                }
                return true
            }
            .sorted { lhs, rhs in
                let lExp = lhs.expiresAt ?? .distantFuture
                let rExp = rhs.expiresAt ?? .distantFuture
                if lExp != rExp { return lExp < rExp }
                if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt < rhs.updatedAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
    }

    public static func estimateRecipeCost(
        recipe: Recipe,
        servings: Int,
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        variantsByID: [UUID: ProductVariant] = [:],
        storePrices: [StoreProductPrice] = [],
        preferredStoreID: UUID? = nil
    ) -> RecipeCostEstimate {
        let targetServings = max(1, servings)
        let scale = Double(targetServings) / Double(max(1, recipe.baseServings))
        let activeFridge = fridgeItems.filter { $0.deletedAt == nil }

        var totalCost: Double = 0
        var hasAnyPrice = false
        var hasMissingPrices = false
        var missingCount = 0

        for ingredient in recipe.ingredients {
            guard let product = productsByID[ingredient.productID], product.deletedAt == nil else {
                continue
            }

            guard let exactNeeded = UnitConverter.toBaseUnit(
                quantity: ingredient.quantity * scale,
                from: ingredient.unit,
                expectedBaseUnit: product.baseUnit,
                gramsPerPiece: product.gramsPerPiece,
                gramsPerPackage: product.gramsPerPackage
            ) else {
                // Оценочные единицы не блокируют готовку и не считаются в точной себестоимости
                continue
            }

            let matching = sortedActiveFridgeItems(
                productID: product.id,
                variantID: ingredient.variantID,
                from: activeFridge
            )
            let available = matching.reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }

            if !ingredient.isOptional && available + 0.0001 < exactNeeded {
                missingCount += 1
            }

            let unitPrice = StorePriceEngine.resolveUnitPrice(
                productID: product.id,
                variantID: ingredient.variantID,
                fridgeItems: activeFridge,
                variantsByID: variantsByID,
                storePrices: storePrices,
                preferredStoreID: preferredStoreID
            )

            if let unitPrice {
                totalCost += unitPrice * exactNeeded
                hasAnyPrice = true
            } else if !ingredient.isOptional {
                hasMissingPrices = true
            }
        }

        let resolvedTotal: Double? = (hasAnyPrice && !hasMissingPrices) ? totalCost : nil
        let perServing = resolvedTotal.map { $0 / Double(targetServings) }

        return RecipeCostEstimate(
            totalCost: resolvedTotal,
            costPerServing: perServing,
            hasMissingPrices: hasMissingPrices,
            availability: missingCount == 0 ? .readyToCook : .missingIngredients(count: missingCount)
        )
    }

    public static func estimateProductSlotCost(
        product: Product,
        quantityInBaseUnit: Double,
        fridgeItems: [FridgeItem],
        variantID: UUID? = nil,
        variantsByID: [UUID: ProductVariant] = [:],
        storePrices: [StoreProductPrice] = [],
        preferredStoreID: UUID? = nil
    ) -> RecipeCostEstimate {
        let needed = max(0, quantityInBaseUnit)
        let matching = sortedActiveFridgeItems(productID: product.id, variantID: variantID, from: fridgeItems)
        let available = matching.reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }
        let unitPrice = StorePriceEngine.resolveUnitPrice(
            productID: product.id,
            variantID: variantID,
            fridgeItems: fridgeItems,
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: preferredStoreID
        )
        let totalCost = unitPrice.map { $0 * needed }
        let isAvailable = available + 0.0001 >= needed

        return RecipeCostEstimate(
            totalCost: totalCost,
            costPerServing: totalCost,
            hasMissingPrices: totalCost == nil,
            availability: isAvailable ? .readyToCook : .missingIngredients(count: 1)
        )
    }

    public static func deductProduct(
        productID: UUID,
        quantityInBaseUnit: Double,
        fridgeItems: [FridgeItem],
        variantID: UUID? = nil,
        now: Date = Date()
    ) -> FridgeItem? {
        guard var item = sortedActiveFridgeItems(productID: productID, variantID: variantID, from: fridgeItems).first
        else {
            return nil
        }

        item.quantityInBaseUnit = max(0, item.quantityInBaseUnit - max(0, quantityInBaseUnit))
        item.updatedAt = now
        return item
    }

    public static func restoreProduct(
        productID: UUID,
        quantityInBaseUnit: Double,
        fridgeItems: [FridgeItem],
        variantID: UUID? = nil,
        now: Date = Date()
    ) -> FridgeItem? {
        guard var item = sortedActiveFridgeItems(productID: productID, variantID: variantID, from: fridgeItems).first
        else {
            return nil
        }

        item.quantityInBaseUnit = item.quantityInBaseUnit + max(0, quantityInBaseUnit)
        item.updatedAt = now
        return item
    }

    /// Атомарное списание ингредиентов для одного или нескольких блюд без создания `PreparedDish`.
    /// Для `variantID == nil` («Любое») списывается жадно в порядке ближайшего срока годности (`expiresAt`).
    public static func deductIngredients(
        dishes: [(recipe: Recipe, servings: Int)],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        now: Date = Date()
    ) -> [FridgeItem] {
        var workingByID = Dictionary(
            uniqueKeysWithValues: fridgeItems.filter { $0.deletedAt == nil }.map { ($0.id, $0) }
        )
        var modifiedIDs: Set<UUID> = []

        for entry in dishes {
            let targetServings = max(1, entry.servings)
            let scale = Double(targetServings) / Double(max(1, entry.recipe.baseServings))

            // Сначала списываем строгие варианты, затем «Любое»
            let orderedIngredients = entry.recipe.ingredients.sorted { lhs, rhs in
                (lhs.variantID != nil && rhs.variantID == nil)
            }

            for ingredient in orderedIngredients {
                guard let product = productsByID[ingredient.productID],
                      let exactNeeded = UnitConverter.toBaseUnit(
                        quantity: ingredient.quantity * scale,
                        from: ingredient.unit,
                        expectedBaseUnit: product.baseUnit,
                        gramsPerPiece: product.gramsPerPiece,
                        gramsPerPackage: product.gramsPerPackage
                      ),
                      exactNeeded > 0
                else {
                    continue
                }

                var remainingToDeduct = exactNeeded
                let candidates = sortedActiveFridgeItems(
                    productID: product.id,
                    variantID: ingredient.variantID,
                    from: Array(workingByID.values)
                )

                for candidate in candidates where remainingToDeduct > 0.0001 {
                    guard var item = workingByID[candidate.id], item.quantityInBaseUnit > 0 else { continue }
                    let taken = min(item.quantityInBaseUnit, remainingToDeduct)
                    item.quantityInBaseUnit = max(0, item.quantityInBaseUnit - taken)
                    item.updatedAt = now
                    workingByID[item.id] = item
                    modifiedIDs.insert(item.id)
                    remainingToDeduct -= taken
                }
            }
        }

        if modifiedIDs.isEmpty {
            return Array(workingByID.values)
        }
        return modifiedIDs.compactMap { workingByID[$0] }
    }

    /// Атомарный расчёт списания продуктов при готовке партии и создания `PreparedDish`.
    public static func cookBatch(
        recipe: Recipe,
        cookedServings: Int,
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        now: Date = Date()
    ) -> CookBatchResult {
        let targetServings = max(1, cookedServings)
        let updatedItems = deductIngredients(
            dishes: [(recipe: recipe, servings: targetServings)],
            productsByID: productsByID,
            fridgeItems: fridgeItems,
            now: now
        )

        let dish = PreparedDish(
            householdID: recipe.householdID,
            recipeID: recipe.id,
            cookedServings: targetServings,
            remainingServings: targetServings,
            cookedAt: now,
            updatedAt: now
        )

        return CookBatchResult(
            updatedFridgeItems: updatedItems,
            preparedDish: dish
        )
    }

    /// Уменьшает остаток порций готового блюда при употреблении/разогреве.
    public static func consumePreparedDish(
        _ dish: PreparedDish,
        servings: Int = 1,
        now: Date = Date()
    ) -> PreparedDish {
        var updated = dish
        updated.remainingServings = max(0, dish.remainingServings - max(1, servings))
        updated.updatedAt = now
        return updated
    }

    /// Перенос купленного товара в холодильник и создание записи в истории покупок.
    public static func completePurchase(
        householdID: UUID,
        product: Product,
        purchasedQuantityInBaseUnit: Double,
        totalPrice: Double,
        existingFridgeItem: FridgeItem?,
        variantID: UUID? = nil,
        purchasedAt: Date = Date(),
        purchasedBy: UUID? = nil
    ) -> PurchaseCompletionResult {
        let safeQuantity = max(0, purchasedQuantityInBaseUnit)
        let safePrice = max(0, totalPrice)
        let unitPrice = safeQuantity > 0 ? safePrice / safeQuantity : 0
        let resolvedVariantID = variantID ?? existingFridgeItem?.variantID

        var item = existingFridgeItem ?? FridgeItem(
            householdID: householdID,
            productID: product.id,
            variantID: resolvedVariantID,
            quantityInBaseUnit: 0,
            lastPricePerBaseUnit: nil,
            updatedAt: purchasedAt
        )
        item.variantID = resolvedVariantID
        item.quantityInBaseUnit += safeQuantity
        if safeQuantity > 0 {
            item.lastPricePerBaseUnit = unitPrice
        }
        item.updatedAt = purchasedAt

        let record = PurchaseRecord(
            householdID: householdID,
            productID: product.id,
            variantID: resolvedVariantID,
            itemName: product.name,
            quantityInBaseUnit: safeQuantity,
            totalPrice: safePrice,
            pricePerBaseUnit: unitPrice,
            purchasedAt: purchasedAt,
            purchasedBy: purchasedBy
        )

        return PurchaseCompletionResult(updatedFridgeItem: item, purchaseRecord: record)
    }

    /// Создаёт запись о списанном по порче / сроку годности продукте.
    public static func makeWasteRecord(
        householdID: UUID,
        product: Product,
        fridgeItem: FridgeItem,
        reason: WasteReason? = nil,
        wastedAt: Date = Date(),
        recordedBy: UUID? = nil,
        calendar: Calendar = .current
    ) -> WasteRecord {
        let safeQty = max(0, fridgeItem.quantityInBaseUnit)
        let rawLoss = max(0, (fridgeItem.lastPricePerBaseUnit ?? 0) * safeQty)
        let roundedLoss = (rawLoss * 100).rounded() / 100

        let resolvedReason: WasteReason
        if let reason {
            resolvedReason = reason
        } else if let expiresAt = fridgeItem.expiresAt,
                  calendar.startOfDay(for: expiresAt) < calendar.startOfDay(for: wastedAt) {
            resolvedReason = .expired
        } else {
            resolvedReason = .spoiled
        }

        return WasteRecord(
            householdID: householdID,
            productID: product.id,
            itemName: product.name,
            category: product.category,
            baseUnit: product.baseUnit,
            quantityInBaseUnit: safeQty,
            estimatedLoss: roundedLoss,
            reason: resolvedReason,
            wastedAt: wastedAt,
            recordedBy: recordedBy,
            updatedAt: wastedAt
        )
    }

    // MARK: - Быстрые действия в Запасах

    public static func quickAdjustmentStep(for baseUnit: BaseUnit) -> Double {
        switch baseUnit {
        case .piece: return 1
        case .gram, .milliliter: return 100
        }
    }

    public static func quickAdjustFridgeItem(
        _ item: FridgeItem,
        baseUnit: BaseUnit,
        direction: Int,
        now: Date = Date()
    ) -> FridgeItem {
        let delta = Double(direction) * quickAdjustmentStep(for: baseUnit)
        var updated = item
        updated.quantityInBaseUnit = max(0, ((item.quantityInBaseUnit + delta) * 100).rounded() / 100)
        updated.updatedAt = now
        return updated
    }

    public static func defaultRestockQuantity(
        for baseUnit: BaseUnit
    ) -> (quantityInBaseUnit: Double, displayUnit: MeasurementUnit) {
        switch baseUnit {
        case .gram: return (500, .gram)
        case .milliliter: return (1000, .liter)
        case .piece: return (1, .piece)
        }
    }

    // MARK: - Хронологическое бронирование остатков по дням

    /// Рассчитывает виртуальное наличие продуктов для активных запланированных слотов (`.planned`)
    /// начиная с `referenceDate` в порядке `(день, приём пищи, updatedAt, id)`.
    /// Строгие `variantID` бронируют только свою разновидность; `variantID == nil` («Любое»)
    /// бронирует любые остатки продукта в порядке ближайшего срока годности.
    public static func evaluateChronologicalAvailability(
        slots: [MealSlot],
        recipesByID: [UUID: Recipe],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        from referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [UUID: RecipeAvailability] {
        let startDay = calendar.startOfDay(for: referenceDate)
        var virtualFridge = fridgeItems
            .filter { $0.deletedAt == nil }
            .sorted { lhs, rhs in
                let lExp = lhs.expiresAt ?? .distantFuture
                let rExp = rhs.expiresAt ?? .distantFuture
                if lExp != rExp { return lExp < rExp }
                if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt < rhs.updatedAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        let mealOrder: [MealType: Int] = [.breakfast: 0, .lunch: 1, .dinner: 2, .snack: 3]
        let plannedSlots = slots
            .filter { slot in
                slot.deletedAt == nil &&
                slot.status == .planned &&
                calendar.startOfDay(for: slot.date) >= startDay
            }
            .sorted { lhs, rhs in
                let lDay = calendar.startOfDay(for: lhs.date)
                let rDay = calendar.startOfDay(for: rhs.date)
                if lDay != rDay { return lDay < rDay }
                let lOrder = mealOrder[lhs.mealType] ?? 9
                let rOrder = mealOrder[rhs.mealType] ?? 9
                if lOrder != rOrder { return lOrder < rOrder }
                if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt < rhs.updatedAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        var result: [UUID: RecipeAvailability] = [:]

        for slot in plannedSlots {
            if let recipeID = slot.recipeID, let recipe = recipesByID[recipeID] {
                let scale = Double(max(1, slot.servings)) / Double(max(1, recipe.baseServings))
                var requiredByKey: [FridgeVariantKey: Double] = [:]
                var optionalOnlyKeys: Set<FridgeVariantKey> = []

                for ingredient in recipe.ingredients {
                    guard let product = productsByID[ingredient.productID],
                          product.deletedAt == nil,
                          let exactNeeded = UnitConverter.toBaseUnit(
                            quantity: ingredient.quantity * scale,
                            from: ingredient.unit,
                            expectedBaseUnit: product.baseUnit,
                            gramsPerPiece: product.gramsPerPiece,
                            gramsPerPackage: product.gramsPerPackage
                          ), exactNeeded > 0 else {
                        continue
                    }

                    let key = FridgeVariantKey(productID: product.id, variantID: ingredient.variantID)
                    requiredByKey[key, default: 0] += exactNeeded
                    if !ingredient.isOptional {
                        optionalOnlyKeys.remove(key)
                    } else if requiredByKey[key] == exactNeeded {
                        optionalOnlyKeys.insert(key)
                    }
                }

                // Для детерминированного учёта строгие варианты проверяем и списываем раньше «Любое»
                let orderedKeys = requiredByKey.keys.sorted { lhs, rhs in
                    if (lhs.variantID != nil) != (rhs.variantID != nil) {
                        return lhs.variantID != nil
                    }
                    if lhs.productID != rhs.productID {
                        return lhs.productID.uuidString < rhs.productID.uuidString
                    }
                    return (lhs.variantID?.uuidString ?? "") < (rhs.variantID?.uuidString ?? "")
                }

                var missingCount = 0
                for key in orderedKeys {
                    let needed = requiredByKey[key] ?? 0
                    let available = availableQuantity(for: key, in: virtualFridge)
                    if !optionalOnlyKeys.contains(key) && available + 0.0001 < needed {
                        missingCount += 1
                    }
                    consumeVirtual(key: key, quantity: needed, in: &virtualFridge)
                }

                result[slot.id] = missingCount == 0 ? .readyToCook : .missingIngredients(count: missingCount)
            } else if let productID = slot.productID,
                      slot.recipeID == nil,
                      let qty = slot.productQuantityInBaseUnit,
                      qty > 0,
                      let product = productsByID[productID],
                      product.deletedAt == nil {
                let key = FridgeVariantKey(productID: productID, variantID: nil)
                let available = availableQuantity(for: key, in: virtualFridge)
                result[slot.id] = (available + 0.0001 >= qty) ? .readyToCook : .missingIngredients(count: 1)
                consumeVirtual(key: key, quantity: qty, in: &virtualFridge)
            }
        }

        return result
    }

    private static func availableQuantity(for key: FridgeVariantKey, in items: [FridgeItem]) -> Double {
        items.reduce(0) { sum, item in
            guard item.productID == key.productID else { return sum }
            if let variantID = key.variantID, item.variantID != variantID {
                return sum
            }
            return sum + max(0, item.quantityInBaseUnit)
        }
    }

    private static func consumeVirtual(key: FridgeVariantKey, quantity: Double, in items: inout [FridgeItem]) {
        var remaining = quantity
        for idx in items.indices where remaining > 0.0001 {
            guard items[idx].productID == key.productID else { continue }
            if let variantID = key.variantID, items[idx].variantID != variantID {
                continue
            }
            let taken = min(items[idx].quantityInBaseUnit, remaining)
            items[idx].quantityInBaseUnit = max(0, items[idx].quantityInBaseUnit - taken)
            remaining -= taken
        }
    }
}
