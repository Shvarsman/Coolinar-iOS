import Foundation

public struct ShoppingRequirement: Identifiable, Sendable, Equatable {
    public var id: UUID { product.id }
    public let product: Product
    public let neededInBaseUnit: Double
    public let availableInBaseUnit: Double
    public let deficitInBaseUnit: Double
    public let estimatedTotalPrice: Double?

    public init(
        product: Product,
        neededInBaseUnit: Double,
        availableInBaseUnit: Double,
        deficitInBaseUnit: Double,
        estimatedTotalPrice: Double?
    ) {
        self.product = product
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

    public var estimatedTotalCost: Double {
        requirements.compactMap(\.estimatedTotalPrice).reduce(0, +)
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
        manualItems: [ShoppingListItem]
    ) -> ShoppingCalculationResult {
        let activeFridgeByProduct = Dictionary(
            fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0) },
            uniquingKeysWith: { first, second in
                first.updatedAt >= second.updatedAt ? first : second
            }
        )

        // Сколько порций каждого рецепта уже готово в холодильнике
        var remainingPreparedByRecipe: [UUID: Int] = [:]
        for dish in preparedDishes where dish.deletedAt == nil && dish.remainingServings > 0 {
            remainingPreparedByRecipe[dish.recipeID, default: 0] += dish.remainingServings
        }

        var neededByProduct: [UUID: Double] = [:]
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
                        expectedBaseUnit: product.baseUnit
                    ) {
                        neededByProduct[product.id, default: 0] += exactBaseQty
                    } else if !ingredient.unit.isExact {
                        // Оценочная единица: добавляется в напоминание «проверить дома», если продукта нет в холодильнике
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
                neededByProduct[product.id, default: 0] += qty
            }
        }

        var requirements: [ShoppingRequirement] = []
        for (productID, needed) in neededByProduct {
            guard let product = productsByID[productID] else { continue }
            let fridgeItem = activeFridgeByProduct[productID]
            let available = fridgeItem?.quantityInBaseUnit ?? 0
            let deficit = max(0, needed - available)

            if deficit > 0.0001 {
                let estimatedPrice = fridgeItem?.lastPricePerBaseUnit.map { $0 * deficit }
                requirements.append(
                    ShoppingRequirement(
                        product: product,
                        neededInBaseUnit: needed,
                        availableInBaseUnit: available,
                        deficitInBaseUnit: deficit,
                        estimatedTotalPrice: estimatedPrice
                    )
                )
            }
        }

        requirements.sort { $0.product.name.localizedCaseInsensitiveCompare($1.product.name) == .orderedAscending }

        var reminders: [TasteReminder] = []
        for (productID, unit) in reminderByProduct {
            // Если этот продукт уже есть в списке покупок с точным количеством — не дублируем
            if requirements.contains(where: { $0.product.id == productID }) {
                continue
            }
            let available = activeFridgeByProduct[productID]?.quantityInBaseUnit ?? 0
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
