import Foundation

public struct NutritionMacros: Sendable, Equatable, Hashable {
    public var calories: Double
    public var protein: Double
    public var fat: Double
    public var carbs: Double

    public static let zero = NutritionMacros(calories: 0, protein: 0, fat: 0, carbs: 0)

    public init(calories: Double, protein: Double, fat: Double, carbs: Double) {
        self.calories = max(0, calories)
        self.protein = max(0, protein)
        self.fat = max(0, fat)
        self.carbs = max(0, carbs)
    }

    public var isZero: Bool {
        calories <= 0.0001 && protein <= 0.0001 && fat <= 0.0001 && carbs <= 0.0001
    }

    public func scaled(by factor: Double) -> NutritionMacros {
        let safeFactor = max(0, factor)
        return NutritionMacros(
            calories: calories * safeFactor,
            protein: protein * safeFactor,
            fat: fat * safeFactor,
            carbs: carbs * safeFactor
        )
    }

    public static func + (lhs: NutritionMacros, rhs: NutritionMacros) -> NutritionMacros {
        NutritionMacros(
            calories: lhs.calories + rhs.calories,
            protein: lhs.protein + rhs.protein,
            fat: lhs.fat + rhs.fat,
            carbs: lhs.carbs + rhs.carbs
        )
    }
}

public struct RecipeNutritionEstimate: Sendable, Equatable, Hashable {
    public let total: NutritionMacros
    public let perServing: NutritionMacros
    public let coveredIngredientsCount: Int
    public let totalExactIngredientsCount: Int
    public let hasMissingNutrition: Bool

    public var hasData: Bool {
        coveredIngredientsCount > 0
    }

    public static let empty = RecipeNutritionEstimate(
        total: .zero,
        perServing: .zero,
        coveredIngredientsCount: 0,
        totalExactIngredientsCount: 0,
        hasMissingNutrition: false
    )
}

public struct DayNutritionSummary: Sendable, Equatable, Hashable {
    /// Сумма КБЖУ по 1 порции каждого блюда в слотах дня (реалистичное потребление на человека).
    public let perServingSum: NutritionMacros
    /// Полная сумма КБЖУ всех запланированных порций за день.
    public let totalPlanned: NutritionMacros
    public let hasMultiServingSlots: Bool
    public let coveredSlotsCount: Int
    public let totalSlotsCount: Int

    public var hasData: Bool {
        coveredSlotsCount > 0
    }

    public static let empty = DayNutritionSummary(
        perServingSum: .zero,
        totalPlanned: .zero,
        hasMultiServingSlots: false,
        coveredSlotsCount: 0,
        totalSlotsCount: 0
    )
}

public enum CalorieLimitStatus: Sendable, Equatable, Hashable {
    case noLimit
    case normal
    case approaching
    case exceeded
}

/// Движок расчёта КБЖУ рецептов (по сырым ингредиентам ÷ порции) и сводки за день.
public enum NutritionEngine {

    public static func calorieLimitStatus(calories: Double, limit: Double?) -> CalorieLimitStatus {
        guard let limit, limit > 0 else { return .noLimit }
        let ratio = max(0, calories) / limit
        if ratio >= 1.0 { return .exceeded }
        if ratio >= 0.85 { return .approaching }
        return .normal
    }

    public static func resolveEffectiveProduct(
        _ base: Product,
        variantID: UUID? = nil,
        variantsByID: [UUID: ProductVariant] = [:]
    ) -> Product {
        if let variantID, let variant = variantsByID[variantID], variant.deletedAt == nil {
            return variant.effectiveProduct(over: base)
        }
        if let defaultVariant = variantsByID.values.first(where: {
            $0.deletedAt == nil && $0.productID == base.id && $0.isDefaultChoice
        }) {
            return defaultVariant.effectiveProduct(over: base)
        }
        return base
    }

    public static func estimateRecipeNutrition(
        recipe: Recipe,
        servings: Int? = nil,
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant] = [:]
    ) -> RecipeNutritionEstimate {
        let baseServings = max(1, recipe.baseServings)
        let targetServings = max(1, servings ?? baseServings)
        let scale = Double(targetServings) / Double(baseServings)

        var total = NutritionMacros.zero
        var covered = 0
        var totalExact = 0
        var hasMissing = false

        for ingredient in recipe.ingredients {
            // Щепотки и «по вкусу» не участвуют в расчёте и не считаются пропусками.
            if ingredient.unit == .pinch || ingredient.unit == .toTaste {
                continue
            }

            guard let baseProduct = productsByID[ingredient.productID], baseProduct.deletedAt == nil else {
                totalExact += 1
                hasMissing = true
                continue
            }

            let product = resolveEffectiveProduct(baseProduct, variantID: ingredient.variantID, variantsByID: variantsByID)
            totalExact += 1

            let scaledQty = max(0, ingredient.quantity) * scale
            guard let gramsOrMl = resolveGramsOrMilliliters(
                quantity: scaledQty,
                unit: ingredient.unit,
                product: product
            ) else {
                hasMissing = true
                continue
            }

            guard product.hasNutrition else {
                hasMissing = true
                continue
            }

            let factor = gramsOrMl / 100.0
            let contribution = NutritionMacros(
                calories: (product.caloriesPer100 ?? 0) * factor,
                protein: (product.proteinPer100 ?? 0) * factor,
                fat: (product.fatPer100 ?? 0) * factor,
                carbs: (product.carbsPer100 ?? 0) * factor
            )
            total = total + contribution
            covered += 1
        }

        let perServing = total.scaled(by: 1.0 / Double(targetServings))
        return RecipeNutritionEstimate(
            total: total,
            perServing: perServing,
            coveredIngredientsCount: covered,
            totalExactIngredientsCount: totalExact,
            hasMissingNutrition: hasMissing
        )
    }

    public static func estimateProductNutrition(
        product: Product,
        variant: ProductVariant? = nil,
        quantityInBaseUnit: Double
    ) -> NutritionMacros? {
        let effective = variant.map { $0.effectiveProduct(over: product) } ?? product
        guard effective.hasNutrition, quantityInBaseUnit > 0 else {
            return nil
        }

        let gramsOrMl: Double
        switch effective.baseUnit {
        case .gram, .milliliter:
            gramsOrMl = quantityInBaseUnit
        case .piece:
            guard let gramsPerPiece = effective.gramsPerPiece, gramsPerPiece > 0 else {
                return nil
            }
            gramsOrMl = quantityInBaseUnit * gramsPerPiece
        }

        let factor = gramsOrMl / 100.0
        return NutritionMacros(
            calories: (effective.caloriesPer100 ?? 0) * factor,
            protein: (effective.proteinPer100 ?? 0) * factor,
            fat: (effective.fatPer100 ?? 0) * factor,
            carbs: (effective.carbsPer100 ?? 0) * factor
        )
    }

    public static func summarizeDayNutrition(
        slots: [MealSlot],
        recipesByID: [UUID: Recipe],
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant] = [:]
    ) -> DayNutritionSummary {
        let activeSlots = slots.filter { $0.deletedAt == nil }
        guard !activeSlots.isEmpty else { return .empty }

        var perServingSum = NutritionMacros.zero
        var totalPlanned = NutritionMacros.zero
        var coveredSlots = 0
        var hasMultiServing = false

        for slot in activeSlots {
            if let recipeID = slot.recipeID {
                let servings = max(1, slot.servings)
                if servings > 1 { hasMultiServing = true }

                guard let recipe = recipesByID[recipeID], recipe.deletedAt == nil else {
                    continue
                }

                let estimate = estimateRecipeNutrition(
                    recipe: recipe,
                    servings: servings,
                    productsByID: productsByID,
                    variantsByID: variantsByID
                )
                guard estimate.hasData else { continue }

                perServingSum = perServingSum + estimate.perServing
                totalPlanned = totalPlanned + estimate.total
                coveredSlots += 1
            } else if let productID = slot.productID,
                      let qty = slot.productQuantityInBaseUnit,
                      qty > 0,
                      let baseProduct = productsByID[productID],
                      baseProduct.deletedAt == nil {
                let effective = resolveEffectiveProduct(baseProduct, variantID: nil, variantsByID: variantsByID)
                guard let macros = estimateProductNutrition(product: effective, quantityInBaseUnit: qty) else {
                    continue
                }
                perServingSum = perServingSum + macros
                totalPlanned = totalPlanned + macros
                coveredSlots += 1
            }
        }

        return DayNutritionSummary(
            perServingSum: perServingSum,
            totalPlanned: totalPlanned,
            hasMultiServingSlots: hasMultiServing,
            coveredSlotsCount: coveredSlots,
            totalSlotsCount: activeSlots.count
        )
    }

    private static func resolveGramsOrMilliliters(
        quantity: Double,
        unit: MeasurementUnit,
        product: Product
    ) -> Double? {
        if let baseAmount = UnitConverter.toBaseUnit(
            quantity: quantity,
            from: unit,
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) {
            switch product.baseUnit {
            case .gram, .milliliter:
                return baseAmount
            case .piece:
                guard let gramsPerPiece = product.gramsPerPiece, gramsPerPiece > 0 else {
                    return nil
                }
                return baseAmount * gramsPerPiece
            }
        }

        // Fallback для ложек у штучных продуктов
        switch unit {
        case .tablespoon:
            return quantity * UnitConverter.baseUnitsPerTablespoon
        case .teaspoon:
            return quantity * UnitConverter.baseUnitsPerTeaspoon
        default:
            return nil
        }
    }
}
