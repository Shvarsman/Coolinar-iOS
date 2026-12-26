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

/// Движок расчёта себестоимости, списания продуктов при готовке и оприходования покупок.
public enum CostAndDeductionEngine {

    public static func estimateRecipeCost(
        recipe: Recipe,
        servings: Int,
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem]
    ) -> RecipeCostEstimate {
        let targetServings = max(1, servings)
        let scale = Double(targetServings) / Double(max(1, recipe.baseServings))
        let fridgeByProduct = Dictionary(
            fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0) },
            uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
        )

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
                expectedBaseUnit: product.baseUnit
            ) else {
                // Оценочные единицы не блокируют готовку и не считаются в точной себестоимости
                continue
            }

            let fridgeItem = fridgeByProduct[product.id]
            let available = fridgeItem?.quantityInBaseUnit ?? 0

            if !ingredient.isOptional && available + 0.0001 < exactNeeded {
                missingCount += 1
            }

            if let unitPrice = fridgeItem?.lastPricePerBaseUnit {
                totalCost += unitPrice * exactNeeded
                hasAnyPrice = true
            } else if !ingredient.isOptional {
                hasMissingPrices = true
            }
        }

        let resolvedTotal = hasAnyPrice ? totalCost : nil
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
        fridgeItems: [FridgeItem]
    ) -> RecipeCostEstimate {
        let needed = max(0, quantityInBaseUnit)
        let fridgeItem = fridgeItems
            .filter { $0.deletedAt == nil && $0.productID == product.id }
            .max(by: { $0.updatedAt < $1.updatedAt })
        let available = fridgeItem?.quantityInBaseUnit ?? 0
        let totalCost = fridgeItem?.lastPricePerBaseUnit.map { $0 * needed }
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
        now: Date = Date()
    ) -> FridgeItem? {
        guard var item = fridgeItems
            .filter({ $0.deletedAt == nil && $0.productID == productID })
            .max(by: { $0.updatedAt < $1.updatedAt })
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
        now: Date = Date()
    ) -> FridgeItem? {
        guard var item = fridgeItems
            .filter({ $0.deletedAt == nil && $0.productID == productID })
            .max(by: { $0.updatedAt < $1.updatedAt })
        else {
            return nil
        }

        item.quantityInBaseUnit = item.quantityInBaseUnit + max(0, quantityInBaseUnit)
        item.updatedAt = now
        return item
    }

    /// Атомарное списание ингредиентов для одного или нескольких блюд без создания `PreparedDish`.
    public static func deductIngredients(
        dishes: [(recipe: Recipe, servings: Int)],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        now: Date = Date()
    ) -> [FridgeItem] {
        var fridgeByProduct = Dictionary(
            fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0) },
            uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
        )

        for entry in dishes {
            let targetServings = max(1, entry.servings)
            let scale = Double(targetServings) / Double(max(1, entry.recipe.baseServings))

            for ingredient in entry.recipe.ingredients {
                guard let product = productsByID[ingredient.productID],
                      let exactNeeded = UnitConverter.toBaseUnit(
                        quantity: ingredient.quantity * scale,
                        from: ingredient.unit,
                        expectedBaseUnit: product.baseUnit
                      ),
                      var item = fridgeByProduct[product.id]
                else {
                    continue
                }

                item.quantityInBaseUnit = max(0, item.quantityInBaseUnit - exactNeeded)
                item.updatedAt = now
                fridgeByProduct[product.id] = item
            }
        }

        return Array(fridgeByProduct.values)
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
        let scale = Double(targetServings) / Double(max(1, recipe.baseServings))

        var fridgeByProduct = Dictionary(
            fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0) },
            uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
        )

        for ingredient in recipe.ingredients {
            guard let product = productsByID[ingredient.productID],
                  let exactNeeded = UnitConverter.toBaseUnit(
                    quantity: ingredient.quantity * scale,
                    from: ingredient.unit,
                    expectedBaseUnit: product.baseUnit
                  ),
                  var item = fridgeByProduct[product.id]
            else {
                continue
            }

            item.quantityInBaseUnit = max(0, item.quantityInBaseUnit - exactNeeded)
            item.updatedAt = now
            fridgeByProduct[product.id] = item
        }

        let dish = PreparedDish(
            householdID: recipe.householdID,
            recipeID: recipe.id,
            cookedServings: targetServings,
            remainingServings: targetServings,
            cookedAt: now,
            updatedAt: now
        )

        return CookBatchResult(
            updatedFridgeItems: Array(fridgeByProduct.values),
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
        purchasedAt: Date = Date(),
        purchasedBy: UUID? = nil
    ) -> PurchaseCompletionResult {
        let safeQuantity = max(0, purchasedQuantityInBaseUnit)
        let safePrice = max(0, totalPrice)
        let unitPrice = safeQuantity > 0 ? safePrice / safeQuantity : 0

        var item = existingFridgeItem ?? FridgeItem(
            householdID: householdID,
            productID: product.id,
            quantityInBaseUnit: 0,
            lastPricePerBaseUnit: nil,
            updatedAt: purchasedAt
        )
        item.quantityInBaseUnit += safeQuantity
        if safeQuantity > 0 {
            item.lastPricePerBaseUnit = unitPrice
        }
        item.updatedAt = purchasedAt

        let record = PurchaseRecord(
            householdID: householdID,
            productID: product.id,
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
    /// Реальные `fridgeItems` не изменяются.
    public static func evaluateChronologicalAvailability(
        slots: [MealSlot],
        recipesByID: [UUID: Recipe],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        from referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [UUID: RecipeAvailability] {
        let startDay = calendar.startOfDay(for: referenceDate)
        let fridgeByProduct = Dictionary(
            fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0) },
            uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
        )
        var remainingByProductID: [UUID: Double] = fridgeByProduct.mapValues { max(0, $0.quantityInBaseUnit) }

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
                var requiredByProductID: [UUID: Double] = [:]
                var optionalOnlyProductIDs: Set<UUID> = []

                for ingredient in recipe.ingredients {
                    guard let product = productsByID[ingredient.productID],
                          product.deletedAt == nil,
                          let exactNeeded = UnitConverter.toBaseUnit(
                            quantity: ingredient.quantity * scale,
                            from: ingredient.unit,
                            expectedBaseUnit: product.baseUnit
                          ), exactNeeded > 0 else {
                        continue
                    }

                    requiredByProductID[product.id, default: 0] += exactNeeded
                    if !ingredient.isOptional {
                        optionalOnlyProductIDs.remove(product.id)
                    } else if requiredByProductID[product.id] == exactNeeded {
                        optionalOnlyProductIDs.insert(product.id)
                    }
                }

                var missingCount = 0
                for (productID, needed) in requiredByProductID {
                    if !optionalOnlyProductIDs.contains(productID) {
                        let available = remainingByProductID[productID] ?? 0
                        if available + 0.0001 < needed {
                            missingCount += 1
                        }
                    }
                }

                result[slot.id] = missingCount == 0 ? .readyToCook : .missingIngredients(count: missingCount)

                for (productID, needed) in requiredByProductID {
                    let available = remainingByProductID[productID] ?? 0
                    remainingByProductID[productID] = max(0, available - needed)
                }
            } else if let productID = slot.productID,
                      slot.recipeID == nil,
                      let qty = slot.productQuantityInBaseUnit,
                      qty > 0,
                      let product = productsByID[productID],
                      product.deletedAt == nil {
                let available = remainingByProductID[productID] ?? 0
                let isAvailable = available + 0.0001 >= qty
                result[slot.id] = isAvailable ? .readyToCook : .missingIngredients(count: 1)
                remainingByProductID[productID] = max(0, available - qty)
            }
        }

        return result
    }
}
