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

// MARK: - Personal Nutrition Goals & Calculator

public enum BiologicalSex: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case male
    case female

    public var localizedTitle: String {
        switch self {
        case .male: return "Мужской"
        case .female: return "Женский"
        }
    }
}

public enum ActivityLevel: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case sedentary
    case light
    case moderate
    case high
    case veryHigh

    public var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .high: return 1.725
        case .veryHigh: return 1.9
        }
    }

    public var localizedTitle: String {
        switch self {
        case .sedentary: return "Минимальная"
        case .light: return "Лёгкая"
        case .moderate: return "Средняя"
        case .high: return "Высокая"
        case .veryHigh: return "Очень высокая"
        }
    }

    public var localizedSubtitle: String {
        switch self {
        case .sedentary: return "Сидячая работа, почти без спорта"
        case .light: return "1–3 лёгкие тренировки в неделю"
        case .moderate: return "3–5 умеренных тренировок в неделю"
        case .high: return "6–7 интенсивных тренировок"
        case .veryHigh: return "Ежедневный спорт или тяжёлый труд"
        }
    }
}

public enum WeightGoal: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case loseMild
    case loseActive
    case maintain
    case recomp
    case gainMild
    case gainActive

    public var calorieAdjustment: Double {
        switch self {
        case .loseMild: return -0.15
        case .loseActive: return -0.20
        case .maintain: return 0.0
        case .recomp: return -0.10
        case .gainMild: return 0.10
        case .gainActive: return 0.15
        }
    }

    public var defaultCalorieMode: CalorieTargetMode {
        switch self {
        case .loseMild, .loseActive, .recomp:
            return .limit
        case .maintain, .gainMild, .gainActive:
            return .goal
        }
    }

    public var localizedTitle: String {
        switch self {
        case .loseMild: return "Похудение (мягко)"
        case .loseActive: return "Похудение (активно)"
        case .maintain: return "Поддержание"
        case .recomp: return "Рекомпозиция"
        case .gainMild: return "Набор массы (плавно)"
        case .gainActive: return "Набор массы (активно)"
        }
    }

    public var shortDeltaLabel: String {
        switch self {
        case .loseMild: return "−15%"
        case .loseActive: return "−20%"
        case .maintain: return "0%"
        case .recomp: return "−10%"
        case .gainMild: return "+10%"
        case .gainActive: return "+15%"
        }
    }
}

public enum MacroPreset: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case balanced
    case highProtein
    case lowCarb
    case proteinOnly
    case caloriesOnly

    public var localizedTitle: String {
        switch self {
        case .balanced: return "Сбалансированный"
        case .highProtein: return "Больше белка"
        case .lowCarb: return "Низкоуглеводный"
        case .proteinOnly: return "Только белок"
        case .caloriesOnly: return "Только калории"
        }
    }

    public var localizedSubtitle: String {
        switch self {
        case .balanced: return "Б 1.5 г/кг · Ж 0.9 г/кг · остальное У"
        case .highProtein: return "Б 2.0 г/кг · Ж 0.85 г/кг · остальное У"
        case .lowCarb: return "Б 1.8 г/кг · У 20% ккал · остальное Ж"
        case .proteinOnly: return "Контроль только граммов белка (1.8 г/кг)"
        case .caloriesOnly: return "Контроль только калорий без норм БЖУ"
        }
    }
}

public enum CalorieTargetMode: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case limit
    case goal

    public var localizedTitle: String {
        switch self {
        case .limit: return "Потолок"
        case .goal: return "Цель"
        }
    }

    public var localizedSubtitle: String {
        switch self {
        case .limit: return "Стараться не превышать"
        case .goal: return "Стараться добрать норму"
        }
    }
}

public enum NutritionGoalMode: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case calculator
    case manual

    public var localizedTitle: String {
        switch self {
        case .calculator: return "Калькулятор"
        case .manual: return "Вручную"
        }
    }
}

public struct BodyMetrics: Codable, Sendable, Equatable, Hashable {
    public var sex: BiologicalSex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double
    public var activity: ActivityLevel

    public init(
        sex: BiologicalSex = .male,
        age: Int = 28,
        heightCm: Double = 175,
        weightKg: Double = 72,
        activity: ActivityLevel = .moderate
    ) {
        self.sex = sex
        self.age = min(100, max(12, age))
        self.heightCm = min(250, max(100, heightCm))
        self.weightKg = min(250, max(30, weightKg))
        self.activity = activity
    }
}

public struct NutritionTargets: Codable, Sendable, Equatable, Hashable {
    public var calories: Double?
    public var protein: Double?
    public var fat: Double?
    public var carbs: Double?
    public var calorieMode: CalorieTargetMode

    public static let empty = NutritionTargets(
        calories: nil,
        protein: nil,
        fat: nil,
        carbs: nil,
        calorieMode: .limit
    )

    public var hasAnyTarget: Bool {
        calories != nil || protein != nil || fat != nil || carbs != nil
    }

    public init(
        calories: Double? = nil,
        protein: Double? = nil,
        fat: Double? = nil,
        carbs: Double? = nil,
        calorieMode: CalorieTargetMode = .limit
    ) {
        self.calories = calories.flatMap { $0 > 0 ? $0 : nil }
        self.protein = protein.flatMap { $0 > 0 ? $0 : nil }
        self.fat = fat.flatMap { $0 > 0 ? $0 : nil }
        self.carbs = carbs.flatMap { $0 > 0 ? $0 : nil }
        self.calorieMode = calorieMode
    }
}

public struct PersonalNutritionProfile: Codable, Sendable, Equatable, Hashable {
    public var mode: NutritionGoalMode
    public var body: BodyMetrics
    public var weightGoal: WeightGoal
    public var macroPreset: MacroPreset
    public var manualTargets: NutritionTargets
    public var isEnabled: Bool
    public var updatedAt: Date

    public init(
        mode: NutritionGoalMode = .calculator,
        body: BodyMetrics = BodyMetrics(),
        weightGoal: WeightGoal = .maintain,
        macroPreset: MacroPreset = .balanced,
        manualTargets: NutritionTargets = .empty,
        isEnabled: Bool = true,
        updatedAt: Date = Date()
    ) {
        self.mode = mode
        self.body = body
        self.weightGoal = weightGoal
        self.macroPreset = macroPreset
        self.manualTargets = manualTargets
        self.isEnabled = isEnabled
        self.updatedAt = updatedAt
    }

    public var effectiveTargets: NutritionTargets {
        guard isEnabled else { return .empty }
        switch mode {
        case .calculator:
            return NutritionGoalEngine.calculate(
                body: body,
                weightGoal: weightGoal,
                macroPreset: macroPreset
            )
        case .manual:
            return manualTargets
        }
    }

    public static func migratedFromLegacyCalorieLimit(
        _ limit: Double,
        now: Date = Date()
    ) -> PersonalNutritionProfile {
        PersonalNutritionProfile(
            mode: .manual,
            body: BodyMetrics(),
            weightGoal: .maintain,
            macroPreset: .caloriesOnly,
            manualTargets: NutritionTargets(calories: limit, calorieMode: .limit),
            isEnabled: limit > 0,
            updatedAt: now
        )
    }
}

public enum NutrientProgressStatus: Sendable, Equatable, Hashable {
    case noTarget
    case inProgress
    case onTrack
    case approaching
    case exceeded
}

/// Движок расчёта персональной нормы КБЖУ по формуле Миффлина — Сан-Жеора.
public enum NutritionGoalEngine {
    public static func calculateBMR(body: BodyMetrics) -> Double {
        let sexConstant: Double = (body.sex == .male) ? 5 : -161
        return 10.0 * body.weightKg + 6.25 * body.heightCm - 5.0 * Double(body.age) + sexConstant
    }

    public static func calculateTDEE(body: BodyMetrics) -> Double {
        calculateBMR(body: body) * body.activity.multiplier
    }

    public static func calculate(
        body: BodyMetrics,
        weightGoal: WeightGoal,
        macroPreset: MacroPreset
    ) -> NutritionTargets {
        let tdee = calculateTDEE(body: body)
        let adjusted = tdee * (1.0 + weightGoal.calorieAdjustment)
        let minCalories: Double = (body.sex == .male) ? 1500 : 1200
        let targetCalories = (max(minCalories, adjusted) / 10.0).rounded() * 10.0
        let minFat = max(0, (body.weightKg * 0.7).rounded())

        switch macroPreset {
        case .caloriesOnly:
            return NutritionTargets(
                calories: targetCalories,
                protein: nil,
                fat: nil,
                carbs: nil,
                calorieMode: weightGoal.defaultCalorieMode
            )

        case .proteinOnly:
            let protein = max(1, (body.weightKg * 1.8).rounded())
            return NutritionTargets(
                calories: nil,
                protein: protein,
                fat: nil,
                carbs: nil,
                calorieMode: .goal
            )

        case .balanced:
            let proteinFactor: Double = (weightGoal == .recomp) ? 1.8 : 1.5
            let protein = max(1, (body.weightKg * proteinFactor).rounded())
            let fat = max(minFat, (body.weightKg * 0.9).rounded())
            let remainingKcal = max(0, targetCalories - protein * 4.0 - fat * 9.0)
            let carbs = (remainingKcal / 4.0).rounded()
            return NutritionTargets(
                calories: targetCalories,
                protein: protein,
                fat: fat,
                carbs: carbs > 0 ? carbs : nil,
                calorieMode: weightGoal.defaultCalorieMode
            )

        case .highProtein:
            let protein = max(1, (body.weightKg * 2.0).rounded())
            let fat = max(minFat, (body.weightKg * 0.85).rounded())
            let remainingKcal = max(0, targetCalories - protein * 4.0 - fat * 9.0)
            let carbs = (remainingKcal / 4.0).rounded()
            return NutritionTargets(
                calories: targetCalories,
                protein: protein,
                fat: fat,
                carbs: carbs > 0 ? carbs : nil,
                calorieMode: weightGoal.defaultCalorieMode
            )

        case .lowCarb:
            let protein = max(1, (body.weightKg * 1.8).rounded())
            let carbs = max(0, (targetCalories * 0.20 / 4.0).rounded())
            let remainingKcal = max(0, targetCalories - protein * 4.0 - carbs * 4.0)
            let fat = max(minFat, (remainingKcal / 9.0).rounded())
            return NutritionTargets(
                calories: targetCalories,
                protein: protein,
                fat: fat,
                carbs: carbs > 0 ? carbs : nil,
                calorieMode: weightGoal.defaultCalorieMode
            )
        }
    }

    public static func calorieStatus(
        actual: Double,
        target: Double?,
        mode: CalorieTargetMode
    ) -> NutrientProgressStatus {
        guard let target, target > 0 else { return .noTarget }
        let ratio = max(0, actual) / target
        switch mode {
        case .limit:
            if ratio >= 1.0 { return .exceeded }
            if ratio >= 0.85 { return .approaching }
            return .inProgress
        case .goal:
            if ratio > 1.15 { return .approaching }
            if ratio >= 0.90 { return .onTrack }
            return .inProgress
        }
    }

    public static func macroStatus(
        actual: Double,
        target: Double?,
        isMinimumGoal: Bool
    ) -> NutrientProgressStatus {
        guard let target, target > 0 else { return .noTarget }
        let ratio = max(0, actual) / target
        if isMinimumGoal {
            return ratio >= 1.0 ? .onTrack : .inProgress
        }
        if ratio > 1.15 { return .approaching }
        if ratio >= 0.85 { return .onTrack }
        return .inProgress
    }
}
